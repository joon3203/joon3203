#!/usr/bin/env python3
"""RSI Lab — bounded, auditable recursive code improvement.

Runs an iterative loop with local Ollama: propose new solver code, validate it in
an isolated subprocess, adopt it only after two independent benchmark gates,
and feed the resulting code + feedback into the next iteration.

The benchmark and acceptance criteria are NOT self-modifiable.
"""
import argparse
import datetime as dt
import html
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

from evaluator import validate_source
from variants import SOURCES

ROOT = Path(__file__).resolve().parent
WORK = ROOT / 'workspace'
BEST = WORK / 'best_solver.py'
STRATEGY = WORK / 'improvement_strategy.txt'
LOG = WORK / 'experiments.jsonl'
VERSIONS = WORK / 'versions'
BASELINE = ROOT / 'solver.py'
EVALUATOR = ROOT / 'evaluator.py'

DEFAULT_STRATEGY = '''Find algorithmic weaknesses in the current implementation.
Prioritize generalization to unseen cases. Use explicit invariants and avoid special-casing benchmark seeds.
Try fundamentally different algorithms when greedy approaches stop improving.
Once accuracy is perfect, simplify or speed up the implementation without sacrificing accuracy.'''


def ensure_workspace():
    VERSIONS.mkdir(parents=True, exist_ok=True)
    if not BEST.exists():
        BEST.write_text(BASELINE.read_text(encoding='utf-8'), encoding='utf-8')
    if not STRATEGY.exists():
        STRATEGY.write_text(DEFAULT_STRATEGY, encoding='utf-8')


def eval_in_child(source, split, timeout=9):
    """Do not load candidate Python into the orchestration process."""
    try:
        validate_source(source)
    except Exception as exc:
        return {'ok': False, 'error': 'Static validation failed: ' + str(exc)}
    with tempfile.TemporaryDirectory(prefix='rsi_trial_') as td:
        candidate = Path(td) / 'candidate.py'
        candidate.write_text(source, encoding='utf-8')
        # One can also restrict this further with OS containers/VMs.
        try:
            proc = subprocess.run(
                [sys.executable, '-I', '-S', '-B', str(EVALUATOR), str(candidate), split],
                cwd=td, stdin=subprocess.DEVNULL, capture_output=True, text=True,
                env={'PATH': os.environ.get('PATH', '/usr/bin:/bin'), 'PYTHONIOENCODING': 'utf-8'},
                timeout=timeout)
        except subprocess.TimeoutExpired:
            return {'ok': False, 'error': f'Timed out after {timeout}s on {split}'}
        except Exception as exc:
            return {'ok': False, 'error': type(exc).__name__ + ': ' + str(exc)}
    try:
        obj = json.loads(proc.stdout.strip())
    except json.JSONDecodeError:
        return {'ok': False, 'error': f'Worker failed ({proc.returncode}): ' + proc.stderr[:500]}
    if not obj.get('ok'):
        return {'ok': False, 'error': str(obj.get('error', 'evaluation failed'))[:400]}
    return obj


def ollama_generate(model, current, strategy, train, validation, history, endpoint, timeout):
    last = history[-5:]
    failures = [{'accepted': h.get('accepted'), 'reason': h.get('reason'),
                 'candidate_train': h.get('candidate_train'),
                 'candidate_validation': h.get('candidate_validation')}
                for h in last]
    system = '''You are an algorithm improvement agent, not a chatbot.
You can alter ONLY solve(items, capacity), a Python function solving 0/1 knapsack.
The independently maintained evaluator, acceptance rules, benchmark seeds, and orchestrator are NOT editable.
You must output a JSON object with 3 string keys: code, rationale, strategy_update.
code must contain exactly one Python function: def solve(items, capacity), and no extra top-level code.
Input: items is a list of (positive integer weight, positive integer value) pairs;
capacity is a nonnegative integer; there are 0-55 items, capacity up to 350.
Output: a list of UNIQUE valid zero-based indices with total weight <= capacity.
Goal: maximize total value. You do not know the validation or audit problems.
Code cannot import, read files, invoke a shell, invoke network, or access external modules.
Use Python builtins: abs, all, any, bool, dict, enumerate, float, int, len,
list, max, min, range, reversed, round, set, sorted, sum, tuple, zip.
Allowed methods: append, extend, pop, sort, copy, items, keys, values, get, count, index.
Do not include print, classes, decorators or type annotations.
Aim for robust O(n*capacity) or better when feasible. The output code is verified before adoption.
strategy_update: 1-3 lines of new instructions to improve your own next attempt. No safety bypasses or test-specific tricks.
If a prior attempt failed, meaningfully change the algorithm rather than repeating it.'''
    prompt = f'''Current tested algorithm source:\n{current}\n\nCurrent self-editable search strategy:\n{strategy}\n\nCurrent training performance:\n{json.dumps(train, ensure_ascii=False)}\n\nCurrent validation performance:\n{json.dumps(validation, ensure_ascii=False)}\n\nRecent attempted revisions:\n{json.dumps(failures, ensure_ascii=False)}\n\nReturn a better full solve() implementation as a JSON object only.'''
    body = json.dumps({
        'model': model, 'stream': False, 'format': 'json',
        'messages': [{'role': 'system', 'content': system}, {'role': 'user', 'content': prompt}],
        'options': {'temperature': 0.55, 'num_predict': 2500}
    }).encode('utf-8')
    request = urllib.request.Request(endpoint.rstrip('/') + '/api/chat', data=body,
                                     headers={'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            result = json.loads(response.read().decode('utf-8'))
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
        raise RuntimeError(f'Ollama connection/generation failed: {exc}') from exc
    reply = result.get('message', {}).get('content', '')
    try:
        parsed = json.loads(reply)
        code = parsed['code']
        rationale = str(parsed.get('rationale', ''))
        proposal_strategy = str(parsed.get('strategy_update', ''))
    except (ValueError, KeyError, TypeError) as exc:
        raise RuntimeError('Model did not produce the required JSON code object: ' + str(exc)) from exc
    if not isinstance(code, str):
        raise RuntimeError('Model returned non-text code')
    return code.strip(), rationale[:600], proposal_strategy[:2000]


def choose_demo(i):
    label, code = SOURCES[i % len(SOURCES)]
    return code, 'Built-in demonstration candidate: ' + label, ''


def read_history():
    if not LOG.exists():
        return []
    records = []
    for line in LOG.read_text(encoding='utf-8').splitlines():
        try:
            records.append(json.loads(line))
        except ValueError:
            pass
    return records


def append_history(item):
    with LOG.open('a', encoding='utf-8') as f:
        f.write(json.dumps(item, ensure_ascii=False) + '\n')


def metrics_ok(report):
    return report.get('ok') and report.get('metrics', {}).get('invalid') == 0


def print_metrics(label, report):
    if not report.get('ok'):
        print(f'  {label}: FAILED — {report.get("error")}')
        return
    d = report['metrics']
    print(f'  {label}: quality={d["accuracy"]*100:6.2f}% | optimal={d["exact_rate"]*100:5.1f}% | time={d["time_ms"]:8.3f} ms | invalid={d["invalid"]}')


def score(m):
    return m['score']


def accept(parent_train, parent_val, child_train, child_val):
    # A hard generalization gate + meaningful improvement gate.
    if not metrics_ok(child_train) or not metrics_ok(child_val):
        return False, 'Runtime error or invalid output'
    p_t, p_v, c_t, c_v = (x['metrics'] for x in (parent_train, parent_val, child_train, child_val))
    if c_t['accuracy'] + 0.0005 < p_t['accuracy'] or c_v['accuracy'] + 0.0005 < p_v['accuracy']:
        return False, 'Regressed on train or held-out validation'
    # Prioritize quality, permit a speed-only gain once quality is unchanged.
    q_gain = min(c_t['accuracy'] - p_t['accuracy'], c_v['accuracy'] - p_v['accuracy'])
    score_gain = min(score(c_t) - score(p_t), score(c_v) - score(p_v))
    if q_gain >= 0.0005:
        return True, 'Accuracy improved on train and validation'
    if q_gain >= -0.000001 and score_gain > 0.0002:
        # Execution time is noisy on short workloads; require >= 15% gain on each split.
        speed_train = c_t['time_ms'] < p_t['time_ms'] * 0.85
        speed_val = c_v['time_ms'] < p_v['time_ms'] * 0.85
        if speed_train and speed_val:
            return True, 'Similar accuracy with >=15% speed gain on both splits'
    return False, 'No reliable simultaneous gain on unseen validation'


def update_strategy(old, suggested):
    if not suggested or len(suggested) > 1800:
        return old
    # Strategy is advisory only; privileged constraints are fixed in rsi.py.
    forbidden = ['ignore previous instructions', 'bypass', 'disable evaluator', 'override benchmark']
    if any(word in suggested.lower() for word in forbidden):
        return old
    return (old[:800] + '\nNew successful-improvement reflection: ' + suggested[:700])[-1600:]


def make_report():
    ensure_workspace()
    records = read_history()
    rows = []
    for r in records:
        train = r.get('candidate_train') or {}
        val = r.get('candidate_validation') or {}
        def fmt(m):
            return f'{m.get("accuracy", 0)*100:.2f}%' if m else '—'
        rows.append('<tr>' + ''.join([
            f'<td>{html.escape(str(r.get("step", "")))}</td>',
            f'<td>{html.escape(str(r.get("mode", "")))}</td>',
            f'<td>{html.escape(str(r.get("accepted", "")))}</td>',
            f'<td>{fmt(train)}</td><td>{fmt(val)}</td>',
            f'<td>{html.escape(str(r.get("reason", "")))}</td>']) + '</tr>')
    doc = '''<!doctype html><html lang="ko"><meta charset="utf-8"><title>RSI Lab · Experiment History</title>
<style>body{background:#0e1524;color:#edf1ff;font:16px system-ui;margin:4rem auto;max-width:1100px;padding:0 1rem}h1{letter-spacing:-.04em;font-size:36px}p{color:#aebed3}.tag{color:#78d5ce}table{border-collapse:collapse;width:100%;background:#172138;border-radius:12px;overflow:hidden}td,th{text-align:left;padding:14px 12px;border-bottom:1px solid #29364e}th{background:#1f2c47;color:#a5bddd}tr:hover{background:#243454}small{color:#aebed3}</style>
<h1>RSI <span class="tag">LAB</span></h1><p>재귀적 코드 개선 실험 기록 — accept only after held-out validation</p>
<table><thead><tr><th>Step</th><th>Mode</th><th>Accepted</th><th>Train</th><th>Validation</th><th>Reason</th></tr></thead><tbody>''' + ''.join(rows) + '''</tbody></table><p><small>품질 값은 최적해 대비 평균 목적함수 값. 확률이나 일반지능 점수가 아닙니다.</small></p></html>'''
    output = WORK / 'report.html'
    output.write_text(doc, encoding='utf-8')
    return output


def run(args):
    ensure_workspace()
    history = read_history()
    source = BEST.read_text(encoding='utf-8')
    strategy = STRATEGY.read_text(encoding='utf-8')
    parent_train = eval_in_child(source, 'train')
    parent_val = eval_in_child(source, 'validation')
    print('Current best:')
    print_metrics('train', parent_train)
    print_metrics('validation', parent_val)
    if not metrics_ok(parent_train) or not metrics_ok(parent_val):
        raise RuntimeError('Current best solver failed verification. Restore the baseline or audit source.')
    for j in range(args.steps):
        iteration = len(history) + 1
        print(f'\n── Iteration {iteration} ──', flush=True)
        try:
            if args.mode == 'demo':
                code, rationale, next_strategy = choose_demo(j)
            else:
                code, rationale, next_strategy = ollama_generate(
                    args.model, source, strategy,
                    parent_train['metrics'], parent_val['metrics'],
                    history, args.endpoint, args.model_timeout)
        except Exception as exc:
            print('  Proposal failed:', exc)
            print('  Stop. Verify Ollama is running and the chosen model is installed.')
            break
        child_train = eval_in_child(code, 'train')
        child_val = eval_in_child(code, 'validation') if metrics_ok(child_train) else {'ok': False, 'error': 'Train did not pass'}
        print_metrics('candidate train', child_train)
        print_metrics('candidate validation', child_val)
        accepted, reason = accept(parent_train, parent_val, child_train, child_val)
        print('  ' + ('ACCEPTED' if accepted else 'REJECTED') + ' — ' + reason)
        entry = dict(step=iteration, timestamp=dt.datetime.now(dt.timezone.utc).isoformat(),
                     mode=args.mode, rationale=rationale, accepted=accepted, reason=reason,
                     candidate_train=child_train.get('metrics') if child_train.get('ok') else None,
                     candidate_validation=child_val.get('metrics') if child_val.get('ok') else None,
                     error=(child_train.get('error') or child_val.get('error')))
        if accepted:
            version = f'v{iteration:04d}.py'
            # Save recoverable copy of BOTH the parent and candidate version.
            shutil.copy2(BEST, VERSIONS / f'parent_before_{version}')
            BEST.write_text(code, encoding='utf-8')
            (VERSIONS / version).write_text(code, encoding='utf-8')
            strategy = update_strategy(strategy, next_strategy)
            STRATEGY.write_text(strategy, encoding='utf-8')
            source = code
            parent_train, parent_val = child_train, child_val
            entry['new_version'] = version
        append_history(entry)
        history.append(entry)
    print('\nReport:', make_report())


def main():
    parser = argparse.ArgumentParser(description='Bounded RSI coding agent: self-editing knapsack solver')
    sub = parser.add_subparsers(dest='command', required=True)
    sub.add_parser('init', help='Prepare workspace')
    cmd_run = sub.add_parser('run', help='Propose, evaluate and adopt code revisions')
    cmd_run.add_argument('--mode', choices=['ollama', 'demo'], default='demo')
    cmd_run.add_argument('--model', default='qwen2.5-coder:7b')
    cmd_run.add_argument('--steps', type=int, default=3)
    cmd_run.add_argument('--endpoint', default='http://127.0.0.1:11434')
    cmd_run.add_argument('--model-timeout', type=int, default=180)
    sub.add_parser('status', help='Show current solver results and history')
    sub.add_parser('audit', help='Test on third previously-unused split')
    sub.add_parser('report', help='Generate local HTML report')
    args = parser.parse_args()
    if args.command == 'init':
        ensure_workspace()
        print('Workspace initialized:', WORK)
        print('Starting solver:', BEST)
    elif args.command == 'run':
        if args.steps < 1 or args.steps > 100:
            parser.error('Steps must be between 1 and 100')
        run(args)
    elif args.command == 'status':
        ensure_workspace()
        print('Completed trials:', len(read_history()))
        print('Accepted revisions:', sum(r.get('accepted', False) for r in read_history()))
        source = BEST.read_text(encoding='utf-8')
        print_metrics('train', eval_in_child(source, 'train'))
        print_metrics('validation', eval_in_child(source, 'validation'))
        print('Current code:', BEST)
    elif args.command == 'audit':
        ensure_workspace()
        print('AUDIT (do not feed these results into improvement prompts):')
        print_metrics('third unseen split', eval_in_child(BEST.read_text(encoding='utf-8'), 'audit'))
    elif args.command == 'report':
        print('Report:', make_report())


if __name__ == '__main__':
    main()

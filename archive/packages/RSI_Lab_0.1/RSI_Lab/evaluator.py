"""A protected benchmark runner. AI candidates cannot edit this file.

NOTE: Restricted builtins and subprocess timeouts are defense-in-depth for local
experiments, NOT a secure sandbox for adversarial, untrusted Python programs.
"""
import ast
import json
import random
import sys
import time
import traceback
from pathlib import Path

# Disallow all imports, arbitrary Python object inspection, file access, etc.
CALLS = {
    'abs', 'all', 'any', 'bool', 'dict', 'enumerate', 'float', 'int', 'len',
    'list', 'max', 'min', 'range', 'reversed', 'round', 'set', 'sorted',
    'sum', 'tuple', 'zip'
}
ATTRS = {'append', 'extend', 'pop', 'sort', 'copy', 'items', 'keys', 'values', 'get', 'count', 'index'}
SAFE_BUILTINS = {name: __builtins__[name] if isinstance(__builtins__, dict) else getattr(__builtins__, name) for name in CALLS}


def validate_source(source):
    if len(source) > 12000:
        raise ValueError('Source exceeds 12 KB')
    tree = ast.parse(source)
    functions = [n for n in tree.body if isinstance(n, ast.FunctionDef)]
    if len(functions) != 1 or functions[0].name != 'solve' or len(tree.body) != 1:
        raise ValueError('Only one top-level function named solve is allowed')
    fn = functions[0]
    if len(fn.args.args) != 2 or [a.arg for a in fn.args.args] != ['items', 'capacity']:
        raise ValueError('Signature must be solve(items, capacity)')
    if fn.decorator_list or fn.args.defaults or fn.args.kw_defaults:
        raise ValueError('Decorators or default arguments not allowed')
    banned = (
        ast.Import, ast.ImportFrom, ast.ClassDef, ast.AsyncFunctionDef,
        ast.Await, ast.Yield, ast.YieldFrom, ast.Global, ast.Nonlocal,
        ast.Try, ast.With, ast.AsyncWith, ast.Raise, ast.Delete,
        ast.NamedExpr,
    )
    for node in ast.walk(tree):
        if isinstance(node, banned):
            raise ValueError('Disallowed statement: ' + type(node).__name__)
        if isinstance(node, ast.Name) and (node.id.startswith('__') or node.id in {'eval', 'exec', 'compile', 'open', 'input', 'print', 'breakpoint', 'getattr', 'setattr', 'delattr', 'vars', 'globals', 'locals', '__import__'}):
            raise ValueError('Disallowed identifier: ' + node.id)
        if isinstance(node, ast.Attribute) and node.attr not in ATTRS:
            raise ValueError('Disallowed attribute: ' + node.attr)
        if isinstance(node, ast.Call):
            callee = node.func
            if isinstance(callee, ast.Name):
                if callee.id not in CALLS:
                    raise ValueError('Disallowed function call: ' + callee.id)
            elif isinstance(callee, ast.Attribute):
                if callee.attr not in ATTRS:
                    raise ValueError('Disallowed method call: ' + callee.attr)
            else:
                raise ValueError('Indirect function calls not allowed')
    return tree


def load_solver(source):
    compiled = compile(validate_source(source), '<candidate>', 'exec')
    namespace = {'__builtins__': SAFE_BUILTINS}
    exec(compiled, namespace)
    return namespace['solve']


def optimum(items, capacity):
    dp = [0] * (capacity + 1)
    for weight, value in items:
        for c in range(capacity, weight - 1, -1):
            candidate = dp[c - weight] + value
            if candidate > dp[c]:
                dp[c] = candidate
    return dp[capacity]


def make_cases(seed, count):
    rng = random.Random(seed)
    cases = [([], 0), ([], 40), ([(3, 5)], 0), ([(10, 8)], 9),
             ([(10, 60), (20, 100), (30, 120)], 50),
             ([(1, 3)] * 10, 4)]
    for k in range(count - len(cases)):
        n = rng.choice([6, 12, 20, 28, 40, 55])
        capacity = rng.randint(20, 350)
        pattern = k % 5
        items = []
        for i in range(n):
            w = rng.randint(1, 80)
            if pattern == 0:
                v = rng.randint(1, 120)
            elif pattern == 1:
                v = w + rng.randint(0, 35)
            elif pattern == 2:
                v = max(1, 3 * w + rng.randint(-35, 35))
            elif pattern == 3:
                v = rng.choice([1, 5, 100, 180])
            else:
                v = rng.randint(1, 150)
            items.append((w, v))
        cases.append((items, capacity))
    return cases


def evaluate(source, split):
    seeds = {'train': 14021, 'validation': 90381, 'audit': 725903}
    sizes = {'train': 70, 'validation': 90, 'audit': 120}
    if split not in seeds:
        raise ValueError('Unknown split')
    solve = load_solver(source)
    quality = 0.0
    exact = 0
    invalid = 0
    elapsed = 0.0
    errors = []
    cases = make_cases(seeds[split], sizes[split])
    for idx, (items, capacity) in enumerate(cases):
        opt = optimum(items, capacity)
        started = time.perf_counter()
        try:
            # Always give a fresh copy to a candidate to prevent dataset mutation.
            result = solve(items[:], capacity)
            elapsed += time.perf_counter() - started
            if not isinstance(result, (tuple, list)):
                raise ValueError('Must return list or tuple')
            if len(result) > len(items) or any(type(i) is not int or i < 0 or i >= len(items) for i in result):
                raise ValueError('Invalid item index')
            if len(set(result)) != len(result):
                raise ValueError('Duplicate selection')
            weight = sum(items[i][0] for i in result)
            if weight > capacity:
                raise ValueError('Exceeded capacity')
            value = sum(items[i][1] for i in result)
            if value > opt:
                raise ValueError('Exceeded independently computed optimum')
            quality += 1 if opt == 0 else value / opt
            if value == opt:
                exact += 1
        except Exception as exc:
            invalid += 1
            if len(errors) < 4:
                errors.append(f'case {idx}: {type(exc).__name__}: {exc}')
    accuracy = quality / len(cases)
    score = accuracy * 100.0 - elapsed * 0.05
    return dict(split=split, accuracy=round(accuracy, 6), exact_rate=round(exact / len(cases), 6),
                invalid=invalid, cases=len(cases), time_ms=round(elapsed * 1000, 3),
                score=round(score, 6), errors=errors)


if __name__ == '__main__':
    try:
        path = Path(sys.argv[1]).resolve(strict=True)
        split = sys.argv[2]
        print(json.dumps({'ok': True, 'metrics': evaluate(path.read_text(encoding='utf-8'), split)}))
    except Exception as e:
        print(json.dumps({'ok': False, 'error': f'{type(e).__name__}: {e}'}))
        sys.exit(1)

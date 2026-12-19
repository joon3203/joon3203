"""RecursiveLM: an educational decoder-only byte-level language model.

Requires PyTorch. Supports training, text generation, and bounded verification-
gated self-improvement on arithmetic tasks. No model weights are bundled.
"""
from __future__ import annotations
import argparse
import copy
from dataclasses import asdict, dataclass
import hashlib
import json
import math
import random
import re
from pathlib import Path
from typing import Optional

import torch
from torch import nn
from torch.nn import functional as F

PAD = 256
VOCAB = 257  # UTF-8 byte values plus padding
DIGITS = [ord(str(i)) for i in range(10)]


@dataclass
class Config:
    vocab_size: int = VOCAB
    context: int = 64
    d_model: int = 96
    heads: int = 4
    layers: int = 3
    dropout: float = 0.0


class Block(nn.Module):
    def __init__(self, cfg: Config):
        super().__init__()
        self.norm1 = nn.LayerNorm(cfg.d_model)
        self.qkv = nn.Linear(cfg.d_model, cfg.d_model * 3)
        self.proj = nn.Linear(cfg.d_model, cfg.d_model)
        self.norm2 = nn.LayerNorm(cfg.d_model)
        self.mlp = nn.Sequential(
            nn.Linear(cfg.d_model, cfg.d_model * 4), nn.GELU(),
            nn.Linear(cfg.d_model * 4, cfg.d_model))
        self.heads = cfg.heads
        self.dropout = cfg.dropout

    def forward(self, x):
        B, T, C = x.shape
        q, k, v = self.qkv(self.norm1(x)).chunk(3, dim=-1)
        q = q.view(B, T, self.heads, C // self.heads).transpose(1, 2)
        k = k.view(B, T, self.heads, C // self.heads).transpose(1, 2)
        v = v.view(B, T, self.heads, C // self.heads).transpose(1, 2)
        y = F.scaled_dot_product_attention(q, k, v, is_causal=True,
                                            dropout_p=self.dropout if self.training else 0.0)
        y = y.transpose(1, 2).contiguous().view(B, T, C)
        x = x + self.proj(y)
        return x + self.mlp(self.norm2(x))


class GPT(nn.Module):
    def __init__(self, cfg: Config):
        super().__init__()
        assert cfg.d_model % cfg.heads == 0
        self.cfg = cfg
        self.emb = nn.Embedding(cfg.vocab_size, cfg.d_model)
        self.pos = nn.Embedding(cfg.context, cfg.d_model)
        self.blocks = nn.Sequential(*(Block(cfg) for _ in range(cfg.layers)))
        self.norm = nn.LayerNorm(cfg.d_model)
        self.lm_head = nn.Linear(cfg.d_model, cfg.vocab_size, bias=False)
        self.apply(self._init)
        self.lm_head.weight = self.emb.weight  # tied weights

    @staticmethod
    def _init(m):
        if isinstance(m, (nn.Linear, nn.Embedding)):
            nn.init.normal_(m.weight, std=0.02)
            if isinstance(m, nn.Linear) and m.bias is not None:
                nn.init.zeros_(m.bias)

    def forward(self, ids, labels=None):
        B, T = ids.shape
        if T > self.cfg.context:
            raise ValueError(f"Sequence {T} exceeds context {self.cfg.context}")
        positions = torch.arange(T, device=ids.device)
        x = self.emb(ids) + self.pos(positions)[None, :, :]
        logits = self.lm_head(self.norm(self.blocks(x)))
        if labels is None:
            return logits, None
        loss = F.cross_entropy(logits.reshape(-1, logits.shape[-1]),
                               labels.reshape(-1), ignore_index=-100)
        return logits, loss


def choose_device(name='auto'):
    if name != 'auto':
        return torch.device(name)
    return torch.device('mps' if torch.backends.mps.is_available()
                        else 'cuda' if torch.cuda.is_available() else 'cpu')


def b(s: str) -> list[int]:
    return list(s.encode('utf-8'))


def encode_example(prompt: str, answer: str, context: int):
    p, a = b(prompt), b(answer)
    ids = p + a
    if len(ids) > context:
        raise ValueError('Example exceeds context length')
    # Logits at position i predict token at i+1.
    x = ids[:-1]
    labels = [-100] * (len(p) - 1) + ids[len(p):]
    assert len(x) == len(labels)
    return x, labels


def collate(samples, context: int, device):
    xs, ys = [], []
    for p, a in samples:
        x, y = encode_example(p, a, context)
        xs.append(x)
        ys.append(y)
    max_len = max(map(len, xs))
    xbatch = torch.full((len(xs), max_len), PAD, dtype=torch.long)
    ybatch = torch.full((len(xs), max_len), -100, dtype=torch.long)
    for i, (x, y) in enumerate(zip(xs, ys)):
        xbatch[i, :len(x)] = torch.tensor(x)
        ybatch[i, :len(y)] = torch.tensor(y)
    return xbatch.to(device), ybatch.to(device)


def partition(a: int, bb: int) -> str:
    value = hashlib.sha256(f'{a},{bb}'.encode()).digest()[0] % 10
    return 'train' if value < 7 else ('val' if value < 9 else 'test')


def all_tasks(split='train'):
    return [(a, bb) for a in range(10) for bb in range(10) if partition(a, bb) == split]


def sample_pairs(pairs, include_proposer=True):
    data = []
    for a, bb in pairs:
        data.append((f'Q: {a}+{bb}=\nA:', f'{a+bb}\n'))
        if include_proposer:
            data.append(('P:', f' {a}+{bb}\n'))
    return data


def fit(model, dataset, steps, lr, batch_size, device, seed=42):
    if not dataset or steps <= 0:
        raise ValueError('Empty dataset or invalid number of steps')
    rng = random.Random(seed)
    optimizer = torch.optim.AdamW(model.parameters(), lr=lr, weight_decay=0.01)
    model.train()
    old_threads = torch.get_num_threads()
    if device.type == 'cpu':
        torch.set_num_threads(min(old_threads, 4))
    loss_sum = 0.
    try:
        for step in range(steps):
            samples = rng.choices(dataset, k=batch_size)
            x, y = collate(samples, model.cfg.context, device)
            _, loss = model(x, y)
            if not torch.isfinite(loss):
                raise RuntimeError(f'Loss diverged at step {step}')
            optimizer.zero_grad(set_to_none=True)
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            optimizer.step()
            loss_sum += loss.item()
    finally:
        if device.type == 'cpu':
            torch.set_num_threads(old_threads)
    model.eval()
    return round(loss_sum / steps, 5)


@torch.inference_mode()
def next_logits(model, prefix: str, device):
    ids = (b(prefix) if isinstance(prefix, str) else list(prefix))[-model.cfg.context:]
    if not ids:
        raise ValueError('Prefix cannot be empty')
    x = torch.tensor(ids, dtype=torch.long, device=device)[None]
    logits, _ = model(x)
    return logits[0, -1]


def select_token(logits, legal=None, temperature=0):
    if legal is not None:
        logits = logits[legal]
    if temperature <= 0:
        chosen = int(torch.argmax(logits).item())
    else:
        probs = F.softmax(logits.float() / temperature, dim=-1)
        chosen = int(torch.multinomial(probs, 1).item())
    return legal[chosen] if legal is not None else chosen


@torch.inference_mode()
def complete(model, prefix: str, device, max_new_tokens=8, temperature=0):
    output = bytearray()
    prefix_bytes = prefix.encode('utf-8')
    for _ in range(max_new_tokens):
        logits = next_logits(model, prefix_bytes + output, device)
        tok = select_token(logits, temperature=temperature)
        if tok == PAD:
            break
        output.append(tok)
        if tok == 10:
            break
    return output.decode('utf-8', errors='replace')


@torch.inference_mode()
def propose_problem(model, device, temperature=1.0):
    # Each digit is selected by the LLM; arithmetic grammar is an external guardrail.
    a = select_token(next_logits(model, 'P: ', device), DIGITS, temperature) - 48
    bb = select_token(next_logits(model, f'P: {a}+', device), DIGITS, temperature) - 48
    return a, bb


def parse_answer(output):
    m = re.match(r'^\s*(\d{1,2})\s*(?:\n|$)', output)
    return int(m.group(1)) if m else None


@torch.inference_mode()
def score(model, split, device):
    model.eval()
    pairs = all_tasks(split)
    correct = 0
    for a, bb in pairs:
        s = complete(model, f'Q: {a}+{bb}=\nA:', device, 3)
        correct += parse_answer(s) == a + bb
    x, y = collate(sample_pairs(pairs, include_proposer=False), model.cfg.context, device)
    with torch.inference_mode():
        _, loss = model(x, y)
    return {'split': split, 'correct': correct, 'total': len(pairs),
            'accuracy': round(correct / len(pairs), 4) if pairs else 0.0,
            'answer_nll': round(float(loss), 5)}


def save(path, model, meta):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    torch.save({'cfg': asdict(model.cfg), 'model': model.state_dict(), 'meta': meta}, path)


def load(path, device):
    # This program loads only its own local checkpoints. Never load untrusted .pt files.
    obj = torch.load(path, map_location='cpu', weights_only=True)
    model = GPT(Config(**obj['cfg'])).to(device)
    model.load_state_dict(obj['model'])
    model.eval()
    return model, obj.get('meta', {})


def command_init(args):
    random.seed(args.seed)
    torch.manual_seed(args.seed)
    device = choose_device(args.device)
    cfg = Config(context=args.context, d_model=args.width,
                 layers=args.layers, heads=args.heads)
    model = GPT(cfg).to(device)
    all_train = all_tasks('train')
    rng = random.Random(args.seed)
    initial = rng.sample(all_train, min(args.seed_tasks, len(all_train)))
    dataset = sample_pairs(initial)
    loss = fit(model, dataset, args.steps, args.lr, args.batch_size, device, args.seed)
    meta = {'generation': 0, 'seed': args.seed, 'seen_tasks': [list(x) for x in initial],
            'history': [], 'initial_loss': loss}
    val = score(model, 'val', device)
    meta['history'].append({'generation': 0, 'validation': val, 'train_loss': loss})
    save(args.model, model, meta)
    print(json.dumps({'device': str(device), 'params': sum(p.numel() for p in model.parameters()),
                      'train_examples': len(dataset), 'validation': val,
                      'checkpoint': args.model}, ensure_ascii=False, indent=2))


def command_chat(args):
    device = choose_device(args.device)
    model, _ = load(args.model, device)
    if args.prompt:
        print(complete(model, args.prompt, device, args.max_tokens, args.temperature))
        return
    print('Type a prompt. Example: Q: 3+4= then newline and A: (type \\n as two characters). /quit to exit.')
    while True:
        prompt = input('prompt> ')
        if prompt.strip() in ('/quit', '/exit'):
            return
        print('model>', complete(model, prompt.replace('\\n', '\n'), device,
                                 args.max_tokens, args.temperature))


def command_eval(args):
    device = choose_device(args.device)
    model, meta = load(args.model, device)
    splits = [args.split] if args.split != 'all' else ['train', 'val', 'test']
    print(json.dumps({'generation': meta.get('generation', 0),
                      'scores': [score(model, s, device) for s in splits]},
                     ensure_ascii=False, indent=2))


def command_improve(args):
    device = choose_device(args.device)
    model, meta = load(args.model, device)
    rng = random.Random(args.seed)
    old_val = score(model, 'val', device)
    train_pool = set(all_tasks('train'))
    seen = {tuple(item) for item in meta.get('seen_tasks', [])}
    report = []
    for generation in range(1, args.rounds + 1):
        proposed, unique, solved = [], set(), []
        for i in range(args.proposals):
            pair = propose_problem(model, device, temperature=args.temperature)
            proposed.append(pair)
            if pair not in train_pool:
                continue  # protect the holdout splits from training-data contamination
            unique.add(pair)
            a, bb = pair
            prediction = parse_answer(complete(model, f'Q: {a}+{bb}=\nA:', device, 3))
            if prediction == a + bb:
                solved.append(pair)
        # Only proven correct attempts become self-generated training examples.
        # Optional oracle corrections can be enabled explicitly as an assisted mode.
        learning_pairs = set(solved)
        if args.oracle_correction:
            learning_pairs |= unique
        if not learning_pairs:
            info = {'round': generation, 'status': 'no_verified_examples',
                    'proposals': len(proposed), 'valid_unique': len(unique),
                    'self_solved': len(set(solved))}
            report.append(info)
            print(json.dumps(info))
            continue
        # Replay a portion of existing skills, and reinforce model-proposed tasks.
        replay = rng.sample(list(sorted(seen)), min(len(seen), args.replay))
        dataset = sample_pairs(sorted(learning_pairs) + replay)
        candidate = copy.deepcopy(model).to(device)
        loss = fit(candidate, dataset, args.steps, args.lr, args.batch_size, device,
                   seed=args.seed + generation)
        candidate_val = score(candidate, 'val', device)
        accepted = (candidate_val['correct'] > old_val['correct'] or
                    (candidate_val['correct'] == old_val['correct'] and
                     candidate_val['answer_nll'] < old_val['answer_nll'] * 0.99))
        # Never accept worse exact accuracy; accept a tied accuracy only if
        # held-out answer log-loss decreases by at least 1%.
        info = {'round': generation, 'status': 'accepted' if accepted else 'rejected',
                'proposals': len(proposed), 'valid_unique': len(unique),
                'self_solved': len(set(solved)), 'learning_tasks': len(learning_pairs),
                'validation_before': old_val, 'validation_after': candidate_val,
                'training_loss': loss}
        report.append(info)
        print(json.dumps(info, ensure_ascii=False))
        if accepted:
            model = candidate
            old_val = candidate_val
            seen |= learning_pairs
            meta['generation'] = meta.get('generation', 0) + 1
            meta['seen_tasks'] = [list(p) for p in sorted(seen)]
            meta.setdefault('history', []).append(info)
            save(args.model, model, meta)
    # The test set is never used in the adoption decision.
    result = {'model': args.model, 'rounds': report, 'test_after': score(model, 'test', device),
              'validation_after': old_val, 'committed_generation': meta.get('generation', 0)}
    output = Path(args.report)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
    print(f'Report: {output}')


def parser():
    p = argparse.ArgumentParser(description='Bounded recursive self-improving decoder-only GPT')
    subs = p.add_subparsers(dest='command', required=True)
    init = subs.add_parser('init', help='Train a GPT from random weights')
    init.add_argument('--model', default='checkpoints/tiny_gpt.pt')
    init.add_argument('--device', default='auto')
    init.add_argument('--seed', type=int, default=42)
    init.add_argument('--seed-tasks', type=int, default=35)
    init.add_argument('--steps', type=int, default=800)
    init.add_argument('--batch-size', type=int, default=32)
    init.add_argument('--lr', type=float, default=0.001)
    init.add_argument('--context', type=int, default=64)
    init.add_argument('--width', type=int, default=96)
    init.add_argument('--layers', type=int, default=3)
    init.add_argument('--heads', type=int, default=4)
    init.set_defaults(func=command_init)
    chat = subs.add_parser('chat', help='Generate model text')
    chat.add_argument('--model', default='checkpoints/tiny_gpt.pt')
    chat.add_argument('--device', default='auto')
    chat.add_argument('--prompt', default='')
    chat.add_argument('--max-tokens', type=int, default=12)
    chat.add_argument('--temperature', type=float, default=0.)
    chat.set_defaults(func=command_chat)
    ev = subs.add_parser('eval', help='Evaluate on independent partitions')
    ev.add_argument('--model', default='checkpoints/tiny_gpt.pt')
    ev.add_argument('--device', default='auto')
    ev.add_argument('--split', choices=['all', 'train', 'val', 'test'], default='all')
    ev.set_defaults(func=command_eval)
    improve = subs.add_parser('improve', help='Model proposes, solves, checks, trains, gates')
    improve.add_argument('--model', default='checkpoints/tiny_gpt.pt')
    improve.add_argument('--device', default='auto')
    improve.add_argument('--rounds', type=int, default=3)
    improve.add_argument('--proposals', type=int, default=50)
    improve.add_argument('--steps', type=int, default=100)
    improve.add_argument('--lr', type=float, default=0.00035)
    improve.add_argument('--batch-size', type=int, default=32)
    improve.add_argument('--temperature', type=float, default=1.2)
    improve.add_argument('--replay', type=int, default=25)
    improve.add_argument('--seed', type=int, default=108)
    improve.add_argument('--oracle-correction', action='store_true',
                         help='Assisted: verifier labels model failures; not pure self-training')
    improve.add_argument('--report', default='reports/self_improvement.json')
    improve.set_defaults(func=command_improve)
    return p


if __name__ == '__main__':
    args = parser().parse_args()
    args.func(args)

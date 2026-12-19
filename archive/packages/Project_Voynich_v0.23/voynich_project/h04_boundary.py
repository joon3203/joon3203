"""Predict terminal status using only the current index and symbol."""
import argparse
from collections import Counter, defaultdict
import hashlib
import json
import math
from pathlib import Path

from h04_second_split import run
from h04_third_control import extract


def fit(words):
    by_index = defaultdict(Counter)
    by_symbol = defaultdict(Counter)
    for word in words:
        for i, c in enumerate(word):
            end = i == len(word) - 1
            by_index[i][end] += 1
            by_symbol[i, c][end] += 1
    return by_index, by_symbol


def predict(model, i, c):
    by_index, by_symbol = model
    pos = by_index.get(i, {})
    local = by_symbol.get((i, c), {})
    p = (1 + pos.get(True, 0)) / (2 + sum(pos.values()))
    q = (16 * p + local.get(True, 0)) / (16 + sum(local.values()))
    return p, q


def scores(tr, te):
    model = fit(tr)
    base = alt = n = 0
    for word in te:
        for i, c in enumerate(word):
            p, q = predict(model, i, c)
            if i != len(word) - 1:
                p, q = 1 - p, 1 - q
            base -= math.log2(p)
            alt -= math.log2(q)
            n += 1
    return dict(index_loss=base/n, symbol_loss=alt/n, gain=(base-alt)/n, n=n)


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    for key in ('zl', 'it', 'hist', 'eng', 'out'):
        p.add_argument(key, type=Path)
    a = p.parse_args()
    en, hsh = extract(a.eng)
    result = run(a.zl, a.it, a.hist, en, hsh, scores)
    plan = Path(__file__).parent / 'reports/H04_BOUNDARY_PLAN.md'
    result['plan_sha256'] = hashlib.sha256(plan.read_bytes()).hexdigest()
    a.out.write_text(json.dumps(result, indent=2) + '\n')

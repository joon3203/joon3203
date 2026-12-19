"""Match held-out tokens after removing every spelling in the full training pool."""
import argparse
import hashlib
import json
from pathlib import Path

from h04_boundary_order import scores as order
from h04_historical import compare
from h04_second_split import run
from h04_third_control import extract


def novel(train, test):
    vocabulary = set(train)
    return [word for word in test if word not in vocabulary]


def novel_compare(sources, exclude_q, score):
    filtered = {k: (tr, novel(tr, te)) for k, (tr, te) in sources.items()}
    def checked(train, test):
        assert set(train).isdisjoint(test)
        return dict(score(train, test), unique_test=len(set(test)))
    out = compare(filtered, exclude_q, checked)
    out['test_pool_tokens_before_after'] = {k: [len(sources[k][1]), len(te)] for k, (_, te) in filtered.items()}
    return out


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    for key in ('zl', 'it', 'hist', 'eng', 'out'):
        p.add_argument(key, type=Path)
    a = p.parse_args()
    en, sha = extract(a.eng)
    r = run(a.zl, a.it, a.hist, en, sha, order, compare_fn=novel_compare)
    r['plan_sha256'] = hashlib.sha256((Path(__file__).parent/'reports/H04_BOUNDARY_NOVEL_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(r, indent=2)+'\n')

"""A matched within-token shuffle null of terminal status prediction."""
import argparse
import hashlib
import json
from pathlib import Path
import random

from h04_boundary import scores as boundary
from h04_second_split import run
from h04_third_control import extract


def permute(words, seed):
    rng = random.Random(seed)
    result = []
    for w in words:
        chars = list(w)
        rng.shuffle(chars)
        result.append(''.join(chars))
    return result


def scores(tr, te):
    original = boundary(tr, te)
    null = boundary(permute(tr, 2026121301), permute(te, 2026121302))
    assert original['n'] == null['n']
    assert abs(original['index_loss'] - null['index_loss']) < 1e-12
    return dict(original=original, null=null, order_gain=original['gain']-null['gain'])


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    for key in ('zl','it','hist','eng','out'):
        p.add_argument(key,type=Path)
    a = p.parse_args()
    en,hsh = extract(a.eng)
    result = run(a.zl,a.it,a.hist,en,hsh,scores)
    result['plan_sha256'] = hashlib.sha256((Path(__file__).parent/'reports/H04_BOUNDARY_ORDER_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(result,indent=2)+'\n')

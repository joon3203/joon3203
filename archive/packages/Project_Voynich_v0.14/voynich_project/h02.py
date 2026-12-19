"""Matched initial-letter deletion controls; Python 3.10+ standard library."""
from collections import Counter, defaultdict
from pathlib import Path
from statistics import mean
import hashlib
import json
import random
import argparse

from voynich import parse, split_name

def counts(lines):
    return Counter(w for line in lines for w in line.tokens if w)

def evaluate(train, holdout, *, exact=False, trials=9999, seed=2408):
    strata = defaultdict(lambda: [[], []])
    for word in sorted(holdout):
        if len(word) < 2:
            continue
        f = train[word]
        key = (len(word), word[1], f if exact else f.bit_length())
        strata[key][int(word.startswith('q'))].append(int(word[1:] in train))
    n_q = sum(len(q) for c, q in strata.values())
    all_q_hit = sum(sum(q) for c, q in strata.values())
    n_c = sum(len(c) for c, q in strata.values())
    all_c_hit = sum(sum(c) for c, q in strata.values())
    matched = [(c,q) for c,q in strata.values() if c and q]
    n = sum(len(q) for c,q in matched)
    if not n:
        return {'eligible_q':n_q, 'eligible_controls':n_c, 'matched_q':0}
    obs = sum(sum(q) for c,q in matched)
    expected = sum(len(q)*mean(c) for c,q in matched)
    # For binary response, hypergeometric draws via position sampling.
    pools = [(range(len(c)+len(q)), sum(c)+sum(q), len(q)) for c,q in matched]
    rng = random.Random(seed)
    sim = [sum(sum(i < hits for i in rng.sample(pop, take))
               for pop,hits,take in pools) for _ in range(trials)]
    return dict(eligible_q=n_q, unmatched_pooled_q_rate=all_q_hit/n_q,
                eligible_controls=n_c, unmatched_pooled_control_rate=all_c_hit/n_c,
                matched_q=n, matched_controls=sum(len(c) for c,q in matched),
                strata=len(matched), coverage=n/n_q, q_hits=obs, matched_q_rate=obs/n,
                weighted_matched_control_rate=expected/n, delta=(obs-expected)/n,
                randomization_null_mean=mean(sim)/n,
                upper_tail_p=(1+sum(s >= obs for s in sim))/(1+trials),
                lower_tail_p=(1+sum(s <= obs for s in sim))/(1+trials),
                trials=trials, seed=seed)

def run(path):
    raw=path.read_bytes()
    s=raw.decode('utf-8-sig')
    out={'sha256':hashlib.sha256(raw).hexdigest(),
         'plan_sha256':hashlib.sha256((Path(__file__).parent / 'reports/H02_PLAN.md').read_bytes()).hexdigest()}
    for space in ('drop','split','join'):
        lines=parse(s,space)
        train=[l for l in lines if split_name(l.page)=='train']
        holdout=[l for l in lines if split_name(l.page)=='holdout']
        tc,hc=counts(train),counts(holdout)
        out[space]={'train_pages':len({l.page for l in train}),
                    'holdout_pages':len({l.page for l in holdout}),
                    'train_tokens':tc.total(),'holdout_tokens':hc.total(),
                    'primary_match':evaluate(tc,hc)}
        if space=='drop':
            out[space]['exact_count_match']=evaluate(tc,hc,exact=True)
            out[space]['currier']={k:evaluate(counts([l for l in train if l.language==k]),
                                              counts([l for l in holdout if l.language==k]))
                                    for k in ('A','B')}
    return out

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('source',type=Path)
    p.add_argument('output',type=Path)
    args=p.parse_args()
    args.output.write_text(json.dumps(run(args.source),indent=2)+'\n')

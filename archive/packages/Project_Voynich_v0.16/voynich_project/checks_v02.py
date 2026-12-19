"""Audit corpus intake and test H03 under both uncertain-space choices."""
import hashlib, json, re
from collections import Counter
from pathlib import Path
from voynich import parse, split_name, metrics, adjacency

def run(path):
    raw = path.read_bytes()
    text = raw.decode('utf-8-sig')
    kinds = Counter(m[1][1:2] for ln in text.splitlines()
                    if (m := re.match(r'^<f[^,>]+,([^>]+)>', ln)))
    out = {"sha256": hashlib.sha256(raw).hexdigest(), "locus_types": dict(kinds)}
    strict = parse(text)
    assert len(strict) == kinds['P'], (len(strict), kinds)
    groups = {}
    for group in ('language', 'hand', 'section'):
        groups[group] = {key: {"lines": len(sub), "statistics":
                         {k:v for k,v in metrics(sub).items() if k != 'top_words'}}
                         for key in sorted({getattr(l,group) for l in strict})
                         if (sub := [l for l in strict if getattr(l,group) == key])}
    out['full_metrics_by'] = groups
    out["holdout_boundary_sensitivity"] = {}
    for mode in ('split', 'join'):
        xs = [l for l in parse(text, mode) if split_name(l.page) == 'holdout']
        out["holdout_boundary_sensitivity"][mode] = adjacency(xs, 199, 408)
    return out

if __name__ == '__main__':
    for name in ('ZL3b','IT2a'):
        result = run(Path('data') / (name+'.txt'))
        (Path('reports') / (name+'_audit.json')).write_text(json.dumps(result, indent=2)+'\n')

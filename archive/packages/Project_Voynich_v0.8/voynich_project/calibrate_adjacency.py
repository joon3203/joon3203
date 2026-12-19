"""Monte Carlo calibration of H03 on fixed IVTFF line templates."""
from functools import lru_cache
from statistics import mean
from collections import Counter
from pathlib import Path
from math import sqrt
import argparse, hashlib, json, random
from h03_structure import get_design, read_paragraphs
from voynich import near, split_name
close=lru_cache(maxsize=240000)(near)

def make(tokens, blocks, rng, bias):
    x=tokens[:]
    for group in blocks:
        pending=[tokens[i] for i in group]
        if bias==0:
            rng.shuffle(pending)
            for i,t in zip(group,pending): x[i]=t
            continue
        for i in group:
            valid=[j for j,t in enumerate(pending)
                   if x[i-1] is not None and close(x[i-1],t)]
            k=rng.choice(valid) if valid and rng.random()<bias else rng.randrange(len(pending))
            x[i]=pending.pop(k)
    return x

def assay(lines, rng, bias):
    def score(b):
        return sum(sum(close(x[i],x[i+1]) for i in edges)
                   for words,blocks,edges in lines
                   for x in [make(words,blocks,rng,b)])
    obs=score(bias)
    sim=[score(0) for _ in range(99)]
    n=sum(len(edges) for words,blocks,edges in lines)
    return (obs-mean(sim))/n,(1+sum(k>=obs for k in sim))/100

def wilson(k,n):
    y=k/n
    z=1.96
    den=1+z*z/n
    c=(y+z*z/2/n)/den
    hw=z*sqrt(y*(1-y)/n+z*z/(4*n*n))/den
    return [max(0,c-hw),min(1,c+hw)]

def run(path):
    raw=path.read_bytes()
    rows=read_paragraphs(raw.decode('utf-8-sig'))[0]
    rows=[r for r in rows if split_name(r[0])=='holdout']
    eligible=[(r[-1],blocks,edges) for r in rows
              for _,blocks,edges,_ in [get_design(r[-1])] if edges]
    lines=random.Random(5331).sample(eligible,192)
    rng=random.Random(77501)
    out={}
    for bias in (0,.25,.75):
        effects=[assay(lines,rng,bias) for _ in range(32)]
        detected=sum(p<=.05 for _,p in effects)
        out[str(bias)]={'positive': detected, 'replicates':32,
                        'wilson_95':wilson(detected,32),
                        'mean_delta':mean(d for d,_ in effects),'results':effects}
    return {'source_sha256':hashlib.sha256(raw).hexdigest(),
            'plan_sha256':hashlib.sha256((Path(__file__).parent/'reports/H03_CALIBRATION_PLAN.md').read_bytes()).hexdigest(),
            'lines':len(lines),'edges':sum(len(e) for _,_,e in lines),
            'trials':99,'conditions':out}

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('source',type=Path); p.add_argument('output',type=Path)
    a=p.parse_args()
    a.output.write_text(json.dumps(run(a.source),indent=2)+'\n')

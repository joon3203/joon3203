import json, argparse, hashlib, random
from collections import defaultdict
from functools import lru_cache
from pathlib import Path
from statistics import mean
from voynich import parse, split_name, near

def prepare(lines):
    out = []
    for line in lines:
        s=line.tokens
        valid=[i for i,w in enumerate(s) if w]
        inner=[i for i in valid if 0 < i < len(s)-1]
        if len(inner)<2:
            continue
        eligible=[i for i in valid if i+1<len(s) and s[i+1]]
        core=[i for i in eligible if 0 < i and i+1 < len(s)-1]
        if eligible:
            out.append((line.page,s,valid,inner,eligible,set(core)))
    return out

def test(lines, trials=999, seed=408):
    seq=prepare(lines)
    close=lru_cache(maxsize=240000)(near)
    obs=[0,0]; n=[0,0]
    by_page=defaultdict(lambda:[0,0]); by_page_expected=defaultdict(float)
    def score(s,edges,core):
        total=interior=0
        for i in edges:
            if close(s[i],s[i+1]):
                total+=1
                interior+=i in core
        return total,interior
    for page,s,_,_,edges,core in seq:
        a,b=score(s,edges,core)
        obs[0]+=a;obs[1]+=b;n[0]+=len(edges);n[1]+=len(core)
        by_page[page][0]+=a;by_page[page][1]+=len(edges)
    if not min(n): return {'edges':n}
    result={'lines':len(seq),'pages':len(by_page),'seed':seed,'trials':trials}
    for idx,name in [(3,'fixed_edges'),(2,'unrestricted_same_edges')]:
        rng=random.Random(seed+idx)
        sim=[[],[]]
        for _ in range(trials):
            a=b=0
            for row in seq:
                page,s,_,_,edges,core=row
                pos=row[idx]
                w=[s[i] for i in pos];rng.shuffle(w)
                shuffled=s[:]
                for i,word in zip(pos,w): shuffled[i]=word
                x,y=score(shuffled,edges,core);a+=x;b+=y
                if idx==3: by_page_expected[page]+=x
            sim[0].append(a);sim[1].append(b)
        result[name]={k:dict(edges=n[j],observed=obs[j],observed_rate=obs[j]/n[j],
                             null_rate=mean(sim[j])/n[j],delta=(obs[j]-mean(sim[j]))/n[j],
                             upper_p=(1+sum(s>=obs[j] for s in sim[j]))/(trials+1),
                             lower_p=(1+sum(s<=obs[j] for s in sim[j]))/(trials+1))
                      for j,k in enumerate(('all_eligible','interior_only'))}
    tot=sum(by_page_expected.values())/trials
    result['leave_one_page_out_delta_range']=[
        f((obs[0]-a-tot+by_page_expected[p]/trials)/(n[0]-count)
          for p,(a,count) in by_page.items() if n[0]>count) if len(by_page)>1 else None for f in (min,max)]
    return result

if __name__=='__main__':
    ap=argparse.ArgumentParser()
    ap.add_argument('source',type=Path)
    ap.add_argument('out',type=Path)
    a=ap.parse_args()
    raw=a.source.read_bytes()
    res={'sha256':hashlib.sha256(raw).hexdigest(),'plan_sha256':hashlib.sha256(Path('reports/H03_EDGE_PLAN.md').read_bytes()).hexdigest()}
    for mode in ('drop','split','join'):
        res[mode]=test([l for l in parse(raw.decode('utf-8-sig'),mode) if split_name(l.page)=='holdout'])
    a.out.write_text(json.dumps(res,indent=2)+'\n')

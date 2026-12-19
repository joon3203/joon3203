"""Position conditional on local context, with smoothing fixed before evaluation."""
from collections import defaultdict, Counter
from pathlib import Path
import argparse, hashlib, json, math
from h04_position import gather

A = 26
K = 16

def events(word, order):
    for i in range(1, len(word)):
        yield word[max(0,i-order):i], word[i], i==len(word)-1

def fit(rows, order):
    prev, base, pos = [defaultdict(Counter) for _ in range(3)]
    for _,_,_,_,w in rows:
        for h,c,e in events(w,order):
            prev[h[-1]][c]+=1
            base[len(w),h][c]+=1
            if len(h)==2:
                base[len(w),h[-1]][c]+=1
            pos[len(w),h,e][c]+=1
    return prev,base,pos

def smooth(counter,c,prior):
    return (counter.get(c,0)+K*prior)/(sum(counter.values())+K)

def prob(fit_tables,n,h,c,e):
    prev,base,pos=fit_tables
    f=prev.get(h[-1],{})
    p=(f.get(c,0)+1)/(sum(f.values())+A)
    p=smooth(base.get((n,h[-1]),{}),c,p)
    if len(h)==2:
        p=smooth(base.get((n,h),{}),c,p)
    return p,smooth(pos.get((n,h,e),{}),c,p)

def evaluate(rows, hand, order):
    train=[r for r in rows if r[2]=='train' and r[1]!=hand]
    test=[r for r in rows if r[2]=='holdout' and r[1]==hand]
    assert {r[0] for r in train}.isdisjoint(r[0] for r in test)
    vocab={r[-1] for r in train}
    tables=fit(train,order)
    segments=defaultdict(lambda:[0,0.,0.])
    pages=defaultdict(lambda:[0,0.,0.])
    for f,_,_,_,w in test:
        for h,c,e in events(w,order):
            p,q=prob(tables,len(w),h,c,e)
            l,m=-math.log2(p),-math.log2(q)
            bins=[segments['all'],segments['end' if e else 'inner'],pages[f]]
            if w not in vocab: bins.append(segments['unseen_word'])
            for b in bins:
                b[0]+=1;b[1]+=l;b[2]+=m
    n,u,v=segments['all']
    loo=[((u-x)-(v-y))/(n-k) for k,x,y in pages.values() if n>k]
    return dict(train_words=len(train),test_words=len(test),folios=len(pages),
        loo=[min(loo),max(loo)] if loo else None, segments={
            s:dict(characters=k,base=l/k,position=m/k,gain=(l-m)/k)
            for s,(k,l,m) in segments.items() if k})

def run(path):
    raw=path.read_bytes()
    out={'sha256':hashlib.sha256(raw).hexdigest()}
    for drop in [True,False]:
        rows=[r for r in gather(raw,exclude_q=drop) if r[3]=='inner']
        out['exclude_q' if drop else 'all']={
            f'order_{o}':{h:evaluate(rows,h,o) for h in '123'} for o in [1,2]}
    return out

if __name__=='__main__':
    p=argparse.ArgumentParser()
    for arg in ['zl','it','out']: p.add_argument(arg,type=Path)
    a=p.parse_args()
    d={'ZL3b':run(a.zl),'IT2a':run(a.it),'plan_sha256':hashlib.sha256(
        (Path(__file__).parent/'reports/H04_CONTEXT_PLAN.md').read_bytes()).hexdigest()}
    a.out.write_text(json.dumps(d,indent=2)+'\n')

from collections import defaultdict,Counter
import random,math,json,hashlib,argparse
from pathlib import Path
from h04_context import events,prob
from h04_length import scores as prior
from h04_second_split import run
from h04_third_control import extract

def rows(ws):
    return [(h,c,e,len(w)) for w in ws for h,c,e in events(w,2)]

def scramble(rs,seed):
    group=defaultdict(list)
    for i,(h,c,e,n) in enumerate(rs):
        group[h,e].append(i)
    rng=random.Random(seed)
    out=list(rs)
    for key in sorted(group):
        ix=group[key]
        lengths=[rs[i][3] for i in ix]
        rng.shuffle(lengths)
        for i,n in zip(ix,lengths):
            h,c,e,_=rs[i]
            out[i]=h,c,e,n
    return out

def fit(rs):
    prev,base,pos=[defaultdict(Counter) for _ in range(3)]
    for h,c,e,n in rs:
        prev[h[-1]][c]+=1
        base[n,h][c]+=1
        if len(h)==2:base[n,h[-1]][c]+=1
        pos[n,h,e][c]+=1
    return prev,base,pos

def total(tr,te):
    ts=fit(tr)
    a=b=0.
    for h,c,e,n in te:
        p,q=prob(ts,n,h,c,e)
        a-=math.log2(p);b-=math.log2(q)
    return a/len(te),b/len(te)

def scores(tr,te):
    s=prior(tr,te)
    tr,te=rows(tr),rows(te)
    for seed in (3013,3014):
        a,b=total(scramble(tr,seed),scramble(te,seed+11))
        s[f'S{seed}']=a-b;s[f'S{seed}_pos']=b
    return s

if __name__=='__main__':
    p=argparse.ArgumentParser()
    for k in ('zl','it','hist','eng','out'):p.add_argument(k,type=Path)
    a=p.parse_args()
    en,hsh=extract(a.eng)
    r=run(a.zl,a.it,a.hist,en,hsh,scores)
    r['plan_sha256']=hashlib.sha256((Path(__file__).parent/'reports/H04_LENGTH_NULL_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(r,indent=2)+'\n')

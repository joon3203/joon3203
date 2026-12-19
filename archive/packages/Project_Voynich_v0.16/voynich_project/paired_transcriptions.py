"""Pair already inspected loci across the two EVA transcriptions."""
from collections import Counter
from functools import lru_cache
from pathlib import Path
from statistics import mean
import argparse, hashlib, json, random
from h03_structure import get_design, read_paragraphs
from voynich import near, split_name

close=lru_cache(maxsize=240000)(near)

def common(w,v):
    if len(w)!=len(v): return 'length',None
    if [x is None for x in w]!=[x is None for x in v]: return 'mask',None
    _,g,e,_=get_design(w)
    _,h,f,_=get_design(v)
    edges=sorted(set(e)&set(f))
    if not edges: return 'no_common_edge',None
    return 'eligible',(edges,g,h)

def pack(path,mode):
    raw=path.read_bytes()
    rows=read_paragraphs(raw.decode('utf-8-sig'),mode)[0]
    data={}
    for r in rows:
        if split_name(r[0])=='holdout':
            k=r[:2]
            if k in data: raise ValueError(f'Duplicate {k}')
            data[k]=r[-1]
    return data,hashlib.sha256(raw).hexdigest()

def run(zl,it,mode):
    z,zsha=pack(zl,mode)
    t,tsha=pack(it,mode)
    audit=Counter()
    tab=Counter()
    exact=0
    pool=[[],[]]
    for key in sorted(z.keys() & t.keys()):
        w,v=z[key],t[key]
        decision, design=common(w,v)
        audit[decision]+=1
        if design is None: continue
        edges,*groups=design
        for i in edges:
            aa=w[i:i+2]; bb=v[i:i+2]
            equal=aa==bb
            exact+=equal
            tab[f'{int(close(*aa))}{int(close(*bb))}']+=1
        for out,x,g in zip(pool,(w,v),groups):
            out.append((x,[(a,[x[j] for j in a]) for a in g],edges))
    n=sum(tab.values())
    if not n: raise ValueError('No common eligible edges')
    out={}
    for j,label in enumerate(('ZL3b','IT2a')):
        rng=random.Random(3100+j)
        obs=tab['11']+tab[('10','01')[j]]
        sim=[]
        for _ in range(999):
            score=0
            for w,groups,edges in pool[j]:
                x=w[:]
                for group,base in groups:
                    g=base[:];rng.shuffle(g)
                    for i,tok in zip(group,g): x[i]=tok
                score+=sum(close(x[i],x[i+1]) for i in edges)
            sim.append(score)
        out[label]={'observed':obs,'observed_rate':obs/n,'null_rate':mean(sim)/n,
                    'delta':(obs-mean(sim))/n,'upper_p':(1+sum(k>=obs for k in sim))/1000}
    return {'source_sha256':{'ZL3b':zsha,'IT2a':tsha},
            'holdout_rows':{'ZL3b':len(z),'IT2a':len(t),'common':sum(audit.values())},
            'row_audit':dict(audit),'edges':n,'two_tokens_exact':exact,
            'near_status_ZL_IT':dict(tab),'positive_overlap_fraction':tab['11']/(n-tab['00']),
            'within_transcription':out}

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('zl',type=Path);p.add_argument('it',type=Path);p.add_argument('out',type=Path)
    a=p.parse_args()
    result={m:run(a.zl,a.it,m) for m in ('drop','split','join')}
    result['plan_sha256']=hashlib.sha256((Path(__file__).parent/'reports/H03_PAIRED_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(result,indent=2)+'\n')

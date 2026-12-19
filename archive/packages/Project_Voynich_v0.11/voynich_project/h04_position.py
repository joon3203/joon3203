"""Out-of-hand and out-of-folio prediction of EVA code positions."""
from collections import Counter, defaultdict
from pathlib import Path
from string import ascii_lowercase
import argparse, hashlib, json, math, re
from h03_structure import read_paragraphs
from voynich import split_name

def gather(raw, exclude_q=False):
    for p,_,_,h,_,_,_,tokens in read_paragraphs(raw.decode('utf-8-sig'))[0]:
        if h not in '12345' or len(h)!=1: continue
        folio=re.match(r'f\d+',p); f=folio[0] if folio else p
        for i,w in enumerate(tokens):
            if w is None or not 3<=len(w)<=10 or (exclude_q and 'q' in w): continue
            role='first' if i==0 else 'last' if i==len(tokens)-1 else 'inner'
            yield f,h,split_name(p),role,w

def position(i,n):
    return 'first' if i==0 else 'last' if i==n-1 else 'inner'

def fit(examples):
    pooled=defaultdict(Counter)
    bypos=defaultdict(Counter)
    vocab=set()
    for f,h,s,r,w in examples:
        n=len(w);vocab.add(w)
        pooled[n,r].update(w)
        for i,c in enumerate(w): bypos[n,r,position(i,n)][c]+=1
    return pooled,bypos,vocab

def gain_score(w,role,pooled,bypos,alphabet_size=len(ascii_lowercase)):
    n=len(w)
    base=pooled.get((n,role),{})
    den=sum(base.values())+alphabet_size
    gain=0
    for i,c in enumerate(w):
        v=bypos.get((n,role,position(i,n)),{})
        q=(1+v.get(c,0))/(sum(v.values())+alphabet_size)
        p=(1+base.get(c,0))/den
        gain+=math.log2(q/p)
    return gain

def evaluate(rows,hand,alphabet_size=len(ascii_lowercase)):
    train=[r for r in rows if r[2]=='train' and r[1]!=hand]
    test=[r for r in rows if r[2]=='holdout' and r[1]==hand]
    pooled,bypos,vocab=fit(train)
    g=defaultdict(lambda:[0,0]); new=[0,0]
    for f,h,s,r,w in test:
        gain=gain_score(w,r,pooled,bypos,alphabet_size)
        n=len(w)
        g[f][0]+=gain;g[f][1]+=n
        if w not in vocab:
            new[0]+=gain;new[1]+=n
    score=sum(v[0] for v in g.values()); total=sum(v[1] for v in g.values())
    loo=[(score-x)/(total-n) for x,n in g.values() if n<total]
    return {'train_words':len(train),'test_words':len(test),'test_chars':total,'n_folios':len(g),
            'bits_per_char_gain':score/total if total else None,
            'folio_loo_range':[min(loo),max(loo)] if loo else None,
            'unseen_test_chars':new[1],'unseen_gain':new[0]/new[1] if new[1] else None,
            'eligible':total>=500 and len(g)>=3}

def run(path):
    raw=path.read_bytes()
    out={'sha256':hashlib.sha256(raw).hexdigest()}
    for exclude in (False,True):
        rows=list(gather(raw,exclude))
        results={h:evaluate(rows,h) for h in '12345'}
        eligible=[v for v in results.values() if v['eligible']]
        out['exclude_q' if exclude else 'all']={
            'hands':results, 'eligible_pass':bool(eligible) and all(v['bits_per_char_gain']>=.1 for v in eligible)}
    return out

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('zl',type=Path);p.add_argument('it',type=Path);p.add_argument('out',type=Path)
    a=p.parse_args()
    d={'ZL3b':run(a.zl),'IT2a':run(a.it),
       'plan_sha256':hashlib.sha256((Path(__file__).parent/'reports/H04_POSITION_PLAN.md').read_bytes()).hexdigest()}
    a.out.write_text(json.dumps(d,indent=2)+'\n')

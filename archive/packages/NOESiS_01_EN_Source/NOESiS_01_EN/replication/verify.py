"""Independent truth tables over all worlds. No imports from study.py."""
from itertools import product,combinations
from collections import Counter, defaultdict
from functools import lru_cache
from pathlib import Path
import os,csv
OUT=Path(os.environ.get("OUT","results"))
def universe(n):
    # one optional object per nonzero type, plus a permanent outside object
    size=2**(2**n-1)
    terms=[sum(1<<(v-1) for v in range(1,2**n) if v&(1<<k)) for k in range(n)]
    def worlds(bits):
        # Existence of at least one selected type among 'bits'
        data=bytearray((size+7)//8)
        for i in range(size):
            if i&bits:data[i//8]|=1<<(i%8)
        return int.from_bytes(data,'little')
    allw=(1<<size)-1
    yes=allw
    for m in terms:yes&=worlds(m)
    truth={}
    for i,a in enumerate(terms):
        for j,b in enumerate(terms):
            if i==j:continue
            u,v=worlds(a&~b),worlds(a&b)
            for q,mask in zip('AEIO',[allw^u,allw^v,v,u]):
                truth[q+str(i)+str(j)]=mask
    partition={}
    left,right=terms[0],terms[-1]
    masks=[worlds(left&~right),worlds(left&right),worlds(right&~left)]
    for s in product('01',repeat=3):
        w=allw
        for c,z in zip(s,masks):w&=z if c=='1' else allw^z
        partition[''.join(s)]=w
    return [allw,yes],truth,partition
def mark(S):
    return ''.join(s[0] if len(set(s))==1 else '*' for s in zip(*S))
def flags(S):
    return ''.join(str(int(all('1' in w[i:i+2] for w in S))) for i in (0,1))
def recover(m,b):
    return tuple(''.join(x) for x in product('01',repeat=3)
       if all(u=='*' or u==v for u,v in zip(m,x))
       and all(c=='0' or '1' in x[i:i+2] for i,c in enumerate(b)))
@lru_cache(None)
def audit(S):
    m,b=mark(S),flags(S)
    assert S==recover(m,b)
    # Test all single forbidden patterns by their logical truth on every set of rows.
    Q=[''.join(q) for q in product('01*',repeat=3) if q!=('*','*','*')]
    def answers(T):
        return {q for q in Q if not any(all(x==y or x=='*' for x,y in zip(q,s)) for s in T)}
    D=answers(S)
    valid={i:[] for i in [1,2,3]}
    for size in range(1,len(S)+1):
        for t in combinations(S,size):
            false=answers(t)-D
            for i in valid:
                if all(3-q.count('*')>i for q in false):valid[i].append(set(t))
    k=[len(v[0]) for v in valid.values()]
    costs=[min(len(t) for t in valid[2] if a<=t) for a in valid[1] if len(a)==k[0]]
    return [*k,min(costs),max(costs)],valid
def run():
    data=list(csv.DictReader((OUT/'cases.csv').open()))
    summary=Counter()
    types=defaultdict(dict)
    for n in [3,4]:
        W,H,D=universe(n)
        for row in (r for r in data if int(r['n'])==n):
            e=int(row['nonempty']);w=W[e]
            for p in row['premises'].split():w&=H[p]
            S=tuple(s for s,g in D.items() if w&g)
            assert int(row['sat'])==bool(S) and tuple(row['S'].split())==S
            summary[n,e,row['shape'] or 'UNSAT']+=1
            if not S:continue
            costs,valid=audit(S)
            assert costs==[int(row[key]) for key in ('k1','k2','k3','nested_min','nested_max')]
            t,u,v=[set(row[key].split()) for key in ('stage1','stage2_free','stage2_nested')]
            assert t<=v and t in valid[1] and u in valid[2] and v in valid[2]
            assert [len(t),len(u),len(v)]==[costs[0],costs[1],costs[3]]
            if e:assert recover(mark(S),'11')==S
            types[e].setdefault(S, [mark(S),flags(S),row['shape'],*costs,n,row['premises']])
    assert len(data)==15742 and [len(types[e]) for e in (0,1)]==[34,14]
    with (OUT/'catalogue.csv').open('w',newline='') as f:
        w=csv.writer(f);w.writerow('semantics S mark flags shape k1 k2 k3 nested_min nested_max n witness'.split())
        for e in (0,1):
            for S,vec in sorted(types[e].items()):w.writerow([e,' '.join(S),*vec])
    with (OUT/'counts.csv').open('w',newline='') as f:
        w=csv.writer(f);w.writerow(['n','nonempty','shape','frequency'])
        for k,v in sorted(summary.items()):w.writerow([*k,v])
    print('OK',len(data),'records',sum(int(x['sat']) for x in data),'SAT')
if __name__=='__main__':run()

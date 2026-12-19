"""NOESiS | Python 3.10+ | Run in a directory for regenerated CSVs."""
from itertools import combinations as C, product
from functools import lru_cache
from collections import Counter
import csv, os
from pathlib import Path
OUT=Path(os.environ.get("OUT","results"))
# Output created only by run().
def holds(q,i,j,r):
    a,b=bool(r>>i&1),bool(r>>j&1)
    return dict(A=not a or b,E=not(a and b),I=a and b,O=a and not b)[q]
def col(r,n):
    return {0:0,1:4,3:2,2:1}[(r&1)+2*(r>>(n-1)&1)]
def project(n,ps,ne):
    types=[r for r in range(2**n) if all(holds(q,i,j,r) for q,i,j in ps if q in "AE")]
    demands=[[r for r in types if holds(q,i,j,r)] for q,i,j in ps if q in 'IO']
    if ne: demands.extend([[r for r in types if r>>i&1] for i in range(n)])
    allow={col(r,n) for r in types}
    return tuple(s for s in range(8) if all(c in allow or not s&c for c in [4,2,1])
        and all(any((s|col(r,n))==s for r in d) for d in demands))
def brute(n,ps,ne):
    # Independent set semantics: each bit in a set represents one possible type.
    full=[sum(1<<r for r in range(2**n) if (r>>i)&1) for i in range(n)]
    S=set()
    for w in range(1<<(2**n-1)): # all-zero type can always be added
        sets=[v&(2*w+1) for v in full]
        if ne and not all(sets):continue
        for q,i,j in ps:
            a,b=sets[i],sets[j]
            if not {'A':not(a&~b),'E':not(a&b),'I':a&b,'O':a&~b}[q]:break
        else:
            a,b=sets[0],sets[-1]
            S.add(4*bool(a&~b)+2*bool(a&b)+bool(b&~a))
    return tuple(sorted(S))
def canonical(S):
    bits=[b for b in (4,2,1) if len({s&b for s in S})==2]
    def index(s):return sum(1<<i for i,b in enumerate(bits) if s&b)
    F={index(s) for s in S}
    cube=set(range(2**len(bits)))
    if F==cube:return 'C'+str(len(bits))
    return {(2,3):'V',(3,6):'P',(3,5):'W'}[len(bits),len(S)]
def features(T,t):
    return {(m,s&m) for m in (1,2,4,3,5,6,7) if m.bit_count()==t for s in T}
def encode(T):return ' '.join(format(s,'03b') for s in T)
@lru_cache(None)
def solve(S):
    f,g=features(S,1),features(S,2)
    pool=[T for k in range(1,len(S)+1) for T in C(S,k) if features(T,1)==f]
    k1=len(pool[0]);A=[T for T in pool if len(T)==k1]
    B=[T for T in pool if features(T,2)==g]
    def ext(a):return next(b for b in B if set(a)<=set(b))
    a=min(A,key=lambda a:len(ext(a)))
    assert k1 in [1,2] and len(B[0])<=5
    return dict(shape=canonical(S),S=encode(S),k1=k1,k2=len(B[0]),k3=len(S),
        nested_min=len(ext(a)),nested_max=max(len(ext(t)) for t in A),
        stage1=encode(a),stage2_free=encode(B[0]),stage2_nested=encode(ext(a)),
        missing_pairs=len(g-features(a,2)),feasible_pairs=len(g))
def statements(ps):
    return ' '.join(q+str(i)+str(j) for q,i,j in ps)
def run():
    OUT.mkdir(parents=True,exist_ok=True)
    rows=[];checks=0
    for n in (3,4):
        if n==3:
            cases=product([(q,i,j) for q in 'AEIO' for i,j in [(0,1),(1,0)]],
                          [(q,i,j) for q in 'AEIO' for i,j in [(1,2),(2,1)]])
        else:
            base=[(q,i,j) for q in 'AEIO' for i in range(4) for j in range(4)
                  if i!=j and (q in 'AO' or i<j)]
            cases=(ps for k in range(4) for ps in C(base,k))
        for i,ps in enumerate(cases):
            for ne in [0,1]:
                S=project(n,ps,ne)
                if n==3 or i%173==0:
                    assert S==brute(n,ps,ne),(n,ps,ne,S);checks+=1
                row=dict(n=n,case=i,nonempty=ne,premises=statements(ps),sat=int(bool(S)))
                if S:row.update(solve(S))
                rows.append(row)
    with (OUT/'cases.csv').open('w',newline='') as file:
        w=csv.DictWriter(file,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
    print('Independent checks',checks)
    for n,e in product([3,4],[0,1]):
        R=[r for r in rows if r['n']==n and r['nonempty']==e]
        print(n,e,len(R),Counter(r.get('shape','UNSAT') for r in R))
    for x in sorted(set(r['shape'] for r in rows if r['sat'])):
        print(next(r for r in rows if r.get('shape')==x))
if __name__=='__main__':run()

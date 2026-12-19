"""Extra English-edition check. Python 3.10+. No data files needed."""
from itertools import combinations,product
from collections import Counter
import csv
from pathlib import Path
def encoded(ps,ne):
    # Four named predicates 0,1,2,3. Keep 0,1,2. Drop 3.
    valid=set(range(16))
    demands=[]
    for q,i,j in ps:
        cells={r for r in range(16) if r&(1<<i) and bool(r&(1<<j))==(q in 'EI')}
        if q in 'AE':valid-=cells
        else:demands.append(cells)
    if ne:demands.extend({r for r in range(16) if r&(1<<i)} for i in range(4))
    def proj(ts):return {r&7 for r in ts}
    V=proj(valid)-{0}
    F=[proj(D&valid) for D in demands]
    if any(not f for f in F):return None
    F={frozenset(f) for f in F if 0 not in f}
    F={f for f in F if not any(g<f for g in F)}
    return tuple(sorted(V)),tuple(sorted(tuple(sorted(f)) for f in F))
def truth_tables():
    # A bit in the integer mask identifies one of the 32,768 interpretations.
    vals=[sum(1<<(r-1) for r in range(1,16) if (r>>i)&1) for i in range(4)]
    FULL=(1<<32768)-1
    def present(m):
        a=bytearray(4096)
        for w in range(32768):
            if m&w:a[w//8]|=1<<(w%8)
        return int.from_bytes(a,'little')
    H={}; N=FULL
    for i,a in enumerate(vals):
        N&=present(a)
        for j,b in enumerate(vals):
            x,y=present(a&~b),present(a&b)
            for q,m in zip('AEIO',[FULL^x,FULL^y,y,x]):H[q,i,j]=m
    Z=[present((1<<bit)|(1<<(bit+8))) for bit in range(7)]
    P=[]
    for s in range(128):
        w=FULL
        for bit in range(7):
            if not s&(1<<bit): w&=FULL^Z[bit]
            else:w&=Z[bit]
        P.append(w)
    return [FULL,N],H,P
def decode(rep):
    if rep is None:return ()
    V,F=rep
    return tuple(s for s in range(128) if all(i in V for i in range(1,8) if (s>>(i-1))&1)
                 and all(any((s>>(j-1))&1 for j in f) for f in F))
def run():
    base=[(q,i,j) for q in 'AEIO' for i in range(4) for j in range(4) if i!=j and (q in 'AO' or i<j)]
    W,H,P=truth_tables()
    cache={};out=[]
    for ne in [0,1]:
        sat=loss=0; groups={};counts=Counter()
        for k in range(4):
            for ps in combinations(base,k):
                rep=encoded(ps,ne)
                w=W[ne]
                for p in ps:w&=H[p]
                S=tuple(i for i,x in enumerate(P) if x&w)
                if rep not in cache:cache[rep]=decode(rep)
                assert S==cache[rep]
                if not S:continue
                sat+=1
                # Obtain coordinate marks and existential flags from S.
                union=0;fixed=127
                for s in S:union|=s;fixed&=s
                tests=[sum(1<<(j-1) for j in range(1,8) if (j>>i)&1) for i in range(3)]
                req=tuple(a for a in tests if all(s&a for s in S))
                key=union,fixed,req
                if key not in groups:
                    groups[key]=tuple(s for s in range(128) if s|union==union and s&fixed==fixed and all(s&a for a in req))
                assert set(S)<=set(groups[key])
                loss+=S!=groups[key]
                counts[S]+=1
        out.append([ne,sat,len(counts),len(groups),loss,0])
    print(out)
    return out
if __name__=='__main__':
    import sys
    if not __debug__:raise SystemExit('Assertions required')
    out=run()
    if '--write' in sys.argv:
        with open('three_terms.csv','w',newline='') as f:
            w=csv.writer(f);w.writerow(['nonempty','sat','distinct_families','summary_keys','lossy_flags','lossy_clauses']);w.writerows(out)
    else:
        with (Path(__file__).parent/'three_terms.csv').open() as f:
            assert [list(map(int,r)) for r in list(csv.reader(f))[1:]]==out
        print('Three-term results match.')

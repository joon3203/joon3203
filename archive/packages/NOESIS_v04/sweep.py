"""Exact enumeration. Python >=3.10, standard library. Unit costs, iid fair orientations."""
import itertools as it, csv, json
from functools import cache
from collections import Counter
V='ABCDE'
E=tuple(''.join(x) for x in it.combinations(V,2))
def connected(edges):
    s={'A'}
    for _ in range(4):
        for a,b in edges:
            if a in s or b in s:s.update((a,b))
    return len(s)==5
perms=[dict(zip(V,l+''.join(p)+r)) for p in it.permutations('BCD') for l,r in ['AE','EA']]
def canon(edges):
    return min(tuple(sorted(''.join(sorted((f[x],f[y]))) for x,y in edges)) for f in perms)
def reaches(edges,w):
    graph={v:[] for v in V}
    for i,e in enumerate(edges):
        a,b=e if w>>i&1 else e[::-1]
        graph[a].append(b)
    todo=['A'];s=set(todo)
    for v in todo:
        for u in graph[v]:
            if u not in s:todo.append(u);s.add(u)
    return 'E' in s
def countercheck(edges,w):
    # A true, E false, 8 possible truth assignments to B,C,D
    for t in range(8):
        m=dict(zip(V,[1,t&1,(t>>1)&1,t>>2,0]))
        if all((m[x]<=m[y]) if w>>i&1 else (m[y]<=m[x]) for i,(x,y) in enumerate(edges)):return False
    return True
def solve(edges):
    n=len(edges);N=2**n; mask=N-1
    y=[reaches(edges,w) for w in range(N)]
    assert y==[countercheck(edges,w) for w in range(N)]
    bits=[1<<i for i in range(n)]
    pivotal={b:[w for w in range(N) if not w&b and y[w]!=y[w|b]] for b in bits}
    @cache
    def static(S,skip):
        if S==mask:return (0,())
        size=1<<(n-S.bit_count())
        if not skip:
            live={w&S for w in range(N) if y[w]} & {w&S for w in range(N) if not y[w]}
        cand=[]
        for b in bits:
            if S&b:continue
            # Given the prefix S, test b iff some completion makes it decisive.
            k=len({w&S for w in pivotal[b]}) if skip else len(live)
            rest,order=static(S|b,skip)
            cand.append((k*size+rest,(b,)+order))
        return min(cand)
    @cache
    def dp(S,z):
        if S==mask:return (0,y[z],0)
        ans=[]
        for b in bits:
            if S&b:continue
            L,l,_=dp(S|b,z); R,r,_=dp(S|b,z|b)
            if l==r and l is not None:return (0,l,0)
            ans.append((L+R+(1<<(n-S.bit_count())),b))
        v,b=min(ans)
        return (v,None,b)
    def replay(w,order=None,skip=False):
        S=z=k=0
        for j in range(n+1):
            _,v,b=dp(S,z)
            if v is not None:
                assert v==y[w]
                return k
            if order:
                b=order[j]
                if skip and not any((u&S)==z for u in pivotal[b]):continue
            S|=b;z|=b&w;k+=1
        raise AssertionError
    totals=[];orders=[]
    for skip in (False,True):
        total,order=static(0,skip)
        assert sum(replay(w,order,skip) for w in range(N))==total
        totals.append(total);orders.append(' '.join(edges[b.bit_length()-1] for b in order))
    adaptive=dp(0,0)[0]
    assert sum(replay(w) for w in range(N))==adaptive<=totals[1]<=totals[0]
    dp.cache_clear();static.cache_clear()
    return [sum(y),totals[0]/N,totals[1]/N,adaptive/N,*orders]
if __name__=='__main__':
    count=Counter(canon(g) for n in range(4,11) for g in it.combinations(E,n) if connected(g))
    assert sum(count.values())==728
    with open('graphs.csv','w',newline='') as f:
        out=csv.writer(f);out.writerow('edges m multiplicity positives fixed skip adaptive fixed_order skip_order'.split())
        for g,k in count.items():out.writerow([' '.join(g),len(g),k,*solve(g)])
    print(len(count),sum(k*2**len(g) for g,k in count.items()))
    print('006',solve(('DE','AB','BD','AC','CD')))

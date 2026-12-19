"""Exhaustive within the indicated edge counts. Terminals A,E."""
import sys,itertools as it,csv
import sweep as s,structure as st
from collections import Counter
def test(n,ms):
    V='A'+'BCDFGHI'[:n-2]+'E'
    E=tuple(''.join(x) for x in it.combinations(V,2))
    def connected(g):
        seen={'A'}
        for _ in range(n):
            for a,b in g:
                if a in seen or b in seen:seen.update([a,b])
        return len(seen)==n
    s.V=V
    s.perms=[dict(zip(V,l+''.join(p)+r)) for p in it.permutations(V[1:-1]) for l,r in ['AE','EA']]
    def paths(g):
        adj={v:[] for v in V}
        for a,b in g:adj[a].append(b);adj[b].append(a)
        def dfs(t):
            if t[-1]=='E':yield t;return
            for u in adj[t[-1]]:
                if u not in t:yield from dfs(t+u)
        return list(dfs('A'))
    @s.cache
    def truth(g):
        P=paths(g)
        terms=[]
        for path in P:
            mask=ones=0
            for a,b in zip(path,path[1:]):
                k=1<<g.index(a+b if a+b in g else b+a)
                mask|=k
                if a+b in g:ones|=k
            terms.append((mask,ones))
        return terms
    s.countercheck=lambda g,w:any(w&m==b for m,b in truth(g))
    for m in ms:
        count=Counter(s.canon(g) for g in it.combinations(E,m) if connected(g))
        hist=Counter()
        with open(f'n{n}m{m}.csv','w',newline='') as f:
            out=csv.writer(f);out.writerow('edges multiplicity paths bidirectional positives fixed skip adaptive fixed_order skip_order'.split())
            for g,k in count.items():
                P=paths(g);opp=st.opposite(P);res=s.solve(g)
                out.writerow([' '.join(g),k,' '.join(P),' '.join(opp),*res])
                hist[bool(opp),res[2]>res[3]]+=1
                if bool(opp)!=(res[2]>res[3]):print('exception',g,res,flush=True)
        print(n,m,sum(count.values()),len(count),hist,flush=True)
if __name__=='__main__':test(int(sys.argv[1]),list(map(int,sys.argv[2:])))

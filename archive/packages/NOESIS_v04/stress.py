"""Probe for failures using recursively built series/parallel graphs (exploratory)."""
import random,sweep as s,structure as st
from extend import *
import csv
rng=random.Random(634)
def build(m):
    g=[('A','E')]
    for v in 'BCDFGHIJK'[:m-1]:
        a,b=g.pop(rng.randrange(len(g)))
        if rng.random()<0.35:g.append((a,b))
        g.extend([(a,v),(v,b)])
        if len(g)>=m:break
    return tuple(a+b for a,b in g)
def trial(g):
    # All arcs forward in the constructed DAG. Independently enumerate simple paths.
    s.V=''.join(sorted(set(''.join(g))))
    adj={v:[] for v in s.V}
    for x,y in g:adj[x].append(y);adj[y].append(x)
    def paths(path):
        if path[-1]=='E':yield path;return
        for v in adj[path[-1]]:
            if v not in path:yield from paths(path+v)
    P=list(paths('A'));assert not st.opposite(P)
    terms=[sum(1<<g.index(x+y) for x,y in zip(path,path[1:])) for path in P]
    s.countercheck=lambda g,w:any(w&m==m for m in terms)
    return P,s.solve(g)
if __name__=='__main__':
    with open('stress.csv','w',newline='') as f:
        out=csv.writer(f);out.writerow('edges paths fixed skip adaptive'.split())
        for i in range(160):
            g=build(7+i//55)
            P,r=trial(g)
            out.writerow([' '.join(g),' '.join(P),*r[1:4]])
            if r[2]!=r[3]:
                print(g,P,r,flush=True)
                break

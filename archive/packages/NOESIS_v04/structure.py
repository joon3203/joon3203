from itertools import permutations
from collections import Counter
from csv import DictReader,DictWriter
def paths(edges):
    for n in range(4):
        for p in permutations('BCD',n):
            seq='A'+''.join(p)+'E'
            if all(a+b in edges or b+a in edges for a,b in zip(seq,seq[1:])):yield seq
def opposite(P):
    arcs={a+b for s in P for a,b in zip(s,s[1:])}
    return sorted(e for e in arcs if e[::-1] in arcs and e[0]<e[1])
if __name__=='__main__':
    rows=list(DictReader(open('graphs.csv')))
    for r in rows:
        P=list(paths(r['edges'].split()));opp=opposite(P)
        r.update(paths=' '.join(P),bidirectional=' '.join(opp),gap=float(r['skip'])-float(r['adaptive']))
    with open('structure.csv','w',newline='') as f:
        w=DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
    print(Counter((bool(r['bidirectional']),r['gap']>0) for r in rows))
    for r in rows:
        if (bool(r['bidirectional'])!=(r['gap']>0)) or (r['gap'] and r['m']=='6'):print(r['edges'],r['paths'],r['bidirectional'],r['gap'])

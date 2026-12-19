import csv,itertools
G=[r for r in csv.DictReader(open('graphs.csv')) if r['used']=='5' and r['kind']=='망']
def cross(p,edges):
    return sum((''.join('0' if i in e else '1' for i in p if i in e or i in f) in ('0101','1010')) for e,f in itertools.combinations(edges,2) if set(e).isdisjoint(f))
for g in G:
    es=[e for i,e in enumerate(itertools.combinations('abcde',2)) if int(g['mask'])>>i&1]
    assert int(g['base'])==cross('abcde',es)
    assert int(g['min'])==cross(g['order'],es)==min(cross(('a',)+p,es) for p in itertools.permutations('bcde'))
print(len(G),sum(int(r['base']) for r in G),sum(int(r['min']) for r in G),sum(int(r['min'])<int(r['base']) for r in G))
print(next(r for r in G if r['base']=='3' and r['min']=='0'))

from csv import DictReader
from statistics import mean
rows=list(DictReader(open('graphs.csv')))
for r in rows:
    for k in ('fixed','skip','adaptive'):r[k]=float(r[k])
    r['gain']=r['skip']-r['adaptive']
    r['gain0']=r['fixed']-r['adaptive']
for m in ['all',*map(str,range(4,11))]:
    G=[r for r in rows if m=='all' or r['m']==m]
    print(m,len(G),sum(not r['gain'] for r in G),sum(not r['gain0'] for r in G),*[round(mean(r[k] for r in G),6) for k in ('fixed','skip','adaptive','gain')],max(r['gain'] for r in G))
print(max(rows,key=lambda r:r['gain']))
print(max(rows,key=lambda r:r['gain']/r['skip']))
print('weighted ties',sum(int(r['multiplicity']) for r in rows if not r['gain']))
print('cost sensitivity')
for p in [0,.01,.025,.05,.1,.15,.2,.25,.3]:
    print(p,sum(r['gain']>p for r in rows))

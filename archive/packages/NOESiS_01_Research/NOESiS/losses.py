import csv
from compiler import compile_summary,decode,missed
from study import OUT
with (OUT/'cases.csv').open() as f:data=list(csv.DictReader(f))
with (OUT/'loss.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow('n ne sat changed lost zero_lost one_lost'.split())
 for n in '34':
  for e in '01':
   R=[r for r in data if r['sat']=='1' and r['n']==n and r['nonempty']==e]
   losses=[]
   for r in R:
    S=tuple(int(t,2) for t in r['S'].split())
    m,b=compile_summary(S)
    assert decode(m,b)==S
    z=missed(S)
    assert bool(z)==(S!=decode(m,'00'))
    assert len(z)=={'V':1,'P':1,'W':2}.get(r['shape'],0)
    losses.append(len(z))
   stats=[n,e,len(R),sum(bool(x) for x in losses),sum(losses),losses.count(0),losses.count(1)]
   print(stats);w.writerow(stats)

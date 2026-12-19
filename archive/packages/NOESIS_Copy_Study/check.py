from collections import defaultdict,Counter
import csv,math
by=defaultdict(set);seen=set();ok=Counter();groups=defaultdict(set)
for row in csv.DictReader(open('cases.csv')):
 n,g,d=[int(row[i]) for i in ('size','gap','direction')]
 seq=tuple(map(int,row['read_sequence']));out=tuple(map(int,row['origin']))
 assert sorted(seq)==list(range(0 if d>0 else g,n-g if d>0 else n))
 key=n,g,d,seq
 assert key not in seen
 seen.add(key)
 # A source must be read before an operation overwrites it.
 t={v:i for i,v in enumerate(seq)}
 delta=d*g
 rule=all(t[v+delta]<t[v] for v in seq if v+delta in t)
 snapshot=tuple(x-delta if x-delta in t else x for x in range(n))
 assert rule==(out==snapshot)
 # Predict original source by walking back only across earlier writes.
 def orig(x):
  time=len(seq)
  while x-delta in t and t[x-delta]<time:
   x-=delta;time=t[x]
  return x
 assert tuple(map(orig,range(n)))==out
 ok[n,g,d]+=rule
 by[n,g,d].add(out)
 groups[n,g,d,seq[0]].add(out)
assert len(seen)==sum(2*math.factorial(n-g) for n in range(2,9) for g in range(1,n))
with open('summary.csv','w',newline='') as f:
 w=csv.writer(f);w.writerow(['n','gap','direction','orders','distinct_outputs','snapshot_orders'])
 for (n,g,d),outs in sorted(by.items()):
  length=[len(range(i,n-g,g)) for i in range(g)]
  expected=math.factorial(n-g)//math.prod(math.factorial(j) for j in length)
  assert expected==ok[n,g,d]
  assert 2**max(0,n-2*g)==len(outs)
  w.writerow([n,g,d,math.factorial(n-g),len(outs),expected])
print('tested',len(seen),'cases;',len(by),'families')
print('A B C D right',by[4,1,1], 'preserved',ok[4,1,1])
print('different results with same first read',groups[4,1,1,0])

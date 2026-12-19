"""Python 3.9+; no dependencies. Usage: python3 audit.py [trials.csv]"""
import csv,sys
from fractions import Fraction as F
from itertools import product
from collections import Counter
# Kruger, Wirtz & Miller (2005), Study 1, Results. Unit: changed answer.
gain,loss,tie=1690,838,763
assert gain+loss+tie==3291
print("net:",gain-loss,"ratio:",gain/loss,"harmful share:",loss/3291)
def bounds(g,l,t,k):
    # Min/max gain relative to accepting all revisions, veto exactly k
    assert 0<=k<=g+l+t
    return max(0,k-g-t)-min(k,g),min(k,l)-max(0,k-l-t)
for g,l,t in product(range(5),repeat=3):
    r=[[] for _ in range(g+l+t+1)]
    for a,b,c in product(range(g+1),range(l+1),range(t+1)):
        r[a+b+c].append(b-a)
    for k,v in enumerate(r):
        assert bounds(g,l,t,k)==(min(v),max(v))
print("125 exhaustive small cases passed")
with open("bounds.csv","w",newline="") as f:
    w=csv.writer(f);w.writerow(["veto_count","min_delta","max_delta"])
    for k in range(3292):w.writerow([k,*bounds(gain,loss,tie,k)])
print("veto 500:",bounds(gain,loss,tie,500))
# hypothetical skill, not an observed effect
for bad,good in [(F(1,2),F(1,4)),(F(1,2),F(1,5))]:
    print("hypothetical",bad,good,float(loss*bad-gain*good))
if len(sys.argv)>1:
    ids=set();tot=Counter();n=0
    with open(sys.argv[1],encoding="utf-8-sig") as f:
        for row in csv.DictReader(f):
            key=row["player"],row["item"]
            if not all(key) or key in ids:raise ValueError(key)
            ids.add(key)
            a,b,h=[int(row[x]) for x in ("first","final","keep")]
            if not set((a,b,h))<={0,1}:raise ValueError(row)
            for name,x in dict(first=a,final=b,policy=a if h else b).items():
                tot[name]+=x
            n+=1
    if not n:raise ValueError("empty")
    print("n",n,"correct",dict(tot),"deltas vs first, final",tot['policy']-tot['first'],tot['policy']-tot['final'])

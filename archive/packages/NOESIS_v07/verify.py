"""Python 3.10+. 4x4, bit 0 at upper left. No dependencies."""
from collections import Counter
from functools import cache
from itertools import combinations,product
import csv
def near(i):
 return {j for j in range(16) if abs(i//4-j//4)+abs(i%4-j%4)==1}
adj=[near(i) for i in range(16)]
def assign(S):
 # Try just two opposite scores. Derive the rest using legal pairs.
 d={min(S):1};todo=list(d)
 for i in todo:
  for j in S&adj[i]:
   if j in d:assert d[j]==-d[i]
   else:d[j]=-d[i];todo.append(j)
 return d
@cache
def exact(w):
 if not w:return True
 i=(w&-w).bit_length()-1
 return any(w>>j&1 and exact(w^(1<<i)^(1<<j)) for j in adj[i])
def witness(S,d):
 for k in range(1,1+len(S)//2+1):
  for sign in [1,-1]:
   for U in combinations(sorted(i for i in S if d[i]==sign),k):
    V=S&set().union(*(adj[i] for i in U))
    if len(V)<k:return U,sorted(V)
 return (),[]
def main():
 changes=[]
 for a,d,c,b,e in product([0,1],repeat=5):
  row=a*d or d*c or c*b or b*e
  if row!=(row or e*a):changes.append((a,d,c,b,e))
 assert changes==[(1,0,0,0,1),(1,0,1,0,1)]
 print('AD CBE',changes)
 count=Counter();sizes=Counter();shape=Counter()
 with open('boards.csv','w',newline='') as f:
  out=csv.writer(f);out.writerow('mask area delta exact class U neighbors'.split())
  for w in range(1,65536):
   n=w.bit_count()
   if n%2:continue
   S={i for i in range(16) if w>>i&1};d=assign(S)
   if len(d)!=n:continue
   diff=sum(d.values());ok=exact(w);U,V=(),[]
   if diff:
    label='imbalance';assert not ok
   else:
    U,V=witness(S,d)
    assert (not U)==ok
    label='tiling' if ok else 'local'
    if U:sizes[len(U)]+=1
   count[label]+=1
   def norm(P):
    return tuple(sorted((x-min(a for a,b in P),y-min(b for a,b in P)) for x,y in P))
   forms=[norm([(a*(i%4 if swap else i//4),b*(i//4 if swap else i%4)) for i in S]) for a,b,swap in product([-1,1],[-1,1],[0,1])]
   shape[min(forms),label]+=1
   out.writerow([w,n,diff,int(ok),label,' '.join(map(str,U)),' '.join(map(str,V))])
 print(count,sum(count.values()),sizes)
 print('distinct up to rigid motion',Counter(k for p,k in shape))
if __name__=='__main__':main()

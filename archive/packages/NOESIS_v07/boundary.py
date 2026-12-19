from itertools import combinations
from random import Random
rng=Random(618)
for n in [5,6]:
 adj=[{j for j in range(n*n) if abs(i//n-j//n)+abs(i%n-j%n)==1} for i in range(n*n)]
 P=[{i for i in range(n*n) if (i%n+i//n)%2==s} for s in range(2)]
 for _ in range(20000):
  k=rng.randint(7,min(map(len,P))-1)
  S=set().union(*(rng.sample(sorted(p),k) for p in P))
  seen={min(S)};q=list(seen)
  for i in q:
   for j in (adj[i]&S)-seen:q.append(j);seen.add(j)
  if S!=seen:continue
  match={}
  def add(i,v):
   for j in sorted(adj[i]&S):
    if j in v:continue
    v.add(j)
    if j not in match or add(match[j],v):match[j]=i;return True
   return False
  if all(add(i,set()) for i in sorted(P[0]&S)):continue
  def first():
   for u in range(1,5):
    for p in P:
     for A in combinations(sorted(p&S),u):
      B=set().union(*(adj[i] for i in A))&S
      if len(B)<len(A):return A,sorted(B)
  result=first()
  if result and len(result[0])==4:
   print(n,sorted(S),result);quit()

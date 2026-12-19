from itertools import combinations
from collections import Counter
import csv
def forced(S,n,reverse=False):
 S=set(S);history=[]
 while S:
  ns={i:[j for j in (i-1,i+1,i-n,i+n) if j in S and abs(i//n-j//n)+abs(i%n-j%n)==1] for i in S}
  if any(not adj for adj in ns.values()):return 'isolated',history
  groups={}
  for i,adj in ns.items():
   if len(adj)==1:groups.setdefault(adj[0],[]).append(i)
  if any(len(x)>1 for x in groups.values()):return 'collision',history
  if not groups:return 'unknown',history
  a=sorted(groups,reverse=reverse)[0];b=groups[a][0]
  history.append((a,b));S-={a,b}
 return 'done',history
if __name__=='__main__':
 c=Counter();out=[]
 for r in csv.DictReader(open('boards.csv')):
  S={i for i in range(16) if int(r['mask'])>>i&1}
  s,h=forced(S,4)
  for rev in (False,True):
   k,m=forced(S,4,rev)
   assert k=='unknown' or (k=='done')==bool(int(r['exact']))
  c[r['class'],s,bool(h)]+=1
  out.append([r['mask'],r['class'],s,len(h),k])
 print(c)
 with open('result.csv','w',newline='') as f:
  w=csv.writer(f);w.writerow(['mask','class','rule','pairs','reverse']);w.writerows(out)
 print(forced({2,3,5,6,7,9,12,13,14,16,17,20,21,22,23,24},5))

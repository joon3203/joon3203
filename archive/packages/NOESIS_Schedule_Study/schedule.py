"""Python 3.10+. Exact comparison of simple timetable rules; no personal data."""
from itertools import product,combinations
from collections import Counter
import csv
def oracle(options,capacity):
    return any(all(p.count(j)<=c for j,c in enumerate(capacity)) for p in product(*options))
def decide(options,capacity,mode):
    cap=list(capacity)
    remaining=list(options)
    while remaining:
        remaining=[tuple(j for j in o if cap[j]) for o in remaining]
        if any(not o for o in remaining):return 'no'
        only=Counter(o[0] for o in remaining if len(o)==1)
        if mode=='one' and any(n>1 for n in only.values()):return 'no'
        if only:
            for j,n in only.items():
                if n>cap[j]:return 'no'
                cap[j]-=n
            remaining=[o for o in remaining if len(o)>1]
            continue
        if mode in ('same','tight'):
            for o,n in Counter(remaining).items():
                if n>sum(cap[j] for j in o):return 'no'
        if mode=='tight':
            for o,n in Counter(remaining).items():
                if n==sum(cap[j] for j in o):
                    remaining=[a for a in remaining if a!=o]
                    for j in o:cap[j]=0
                    break
            else:return '?'
            continue
        return '?'
    return 'yes'
def run(cap,f):
    opts=[o for k in range(1,len(cap)+1) for o in combinations(range(len(cap)),k)]
    c=Counter()
    for options in product(opts,repeat=4):
        gold=oracle(options,cap)
        results=[decide(options,cap,m) for m in ('one','capacity','same','tight')]
        for m,v in zip(('one','capacity','same','tight'),results):
            outcome='unknown' if v=='?' else 'correct' if (v=='yes')==gold else 'wrong'
            if m!='one':assert outcome!='wrong'
            c[m,outcome]+=1
        f.writerow([''.join(map(str,cap)),*[''.join('ABCD'[j] for j in o) for o in options],int(gold),*results])
    print(cap,c)
if __name__=='__main__':
    with open('cases.csv','w',newline='') as dest:
        out=csv.writer(dest);out.writerow('capacity p1 p2 p3 p4 possible one capacity_aware same tight'.split())
        for cap in [(2,1,1),(1,1,1,1),(2,1,1,1)]:run(cap,out)

"""The learner sees only the next-state map and a binary observable."""
from itertools import product
import csv
def groups(keys):
    labels={}
    return tuple(labels.setdefault(k,len(labels)) for k in keys)
def refine(next_state,lights):
    c=groups(lights); counts=[len(set(c))]
    while True:
        d=groups([(c[i],c[j]) for i,j in enumerate(next_state)])
        if d==c:return c,counts
        c=d;counts.append(len(set(c)))
def direct(signal):
    # One full turn is enough: all future turns repeat.
    return groups([signal[i:]+signal[:i] for i in range(len(signal))])
def run(n,m):
    light=tuple(int(i%m==0) for i in range(n))
    step=tuple(range(1,n))+(0,)
    c,counts=refine(step,light)
    assert c==direct(light)
    return c,counts
if __name__=='__main__':
    tested=0
    for k in range(1,13):
        for sig in product((0,1),repeat=k):
            assert refine(tuple(range(1,k))+(0,),sig)[0]==direct(sig)
            tested+=1
    print('all binary rings:',tested)
    with open('runs.csv','w',newline='') as f:
        w=csv.writer(f); w.writerow(['N','m','states','horizon','counts'])
        for n in range(2,65):
            for m in range(2,n+1):
                c,count=run(n,m)
                assert len(set(c))==(m if n%m==0 else n)
                w.writerow([n,m,len(set(c)),len(count)-1,' '.join(map(str,count))])
    for n in (8,9,12,256):
        c,count=run(n,3)
        print(n,len(set(c)),len(count)-1,c[:12],count[:10])

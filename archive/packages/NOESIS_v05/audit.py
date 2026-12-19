"""Python 3.10+ standard library. Row index = a+2*b+4*c+8*d."""
from functools import cache
from itertools import permutations
from collections import Counter
import csv
@cache
def split(n,f,i):
    def side(v):
        return sum(((f >> ((x%(1<<i)) + (v<<i) + ((x>>i)<<(i+1)))) & 1)<<x for x in range(1<<(n-1)))
    return side(0),side(1)
def merge(n,l,r):
    return ((1<<n)+l[0]+r[0],1+l[1]+r[1])
@cache
def adaptive(n,f):
    if f==0 or f==(1<<(1<<n))-1:return (0,0)
    return min(merge(n,adaptive(n-1,l),adaptive(n-1,r)) for i in range(n) for l,r in [split(n,f,i)] if l!=r)
@cache
def fixed(n,f,order):
    if f==0 or f==(1<<(1<<n))-1:return (0,0)
    i=order[0];rem=tuple(j-(j>i) for j in order[1:])
    l,r=split(n,f,i)
    a=fixed(n-1,l,rem)
    if l==r:return (2*a[0],a[1])
    return merge(n,a,fixed(n-1,r,rem))
@cache
def fixed_short(n,f,order):
    # only cache n<=3
    return fixed(n,f,order)
def top(f,o):
    i=o[0];rem=tuple(j-(j>i) for j in o[1:])
    l,r=split(4,f,i)
    return merge(4,fixed(3,l,rem),fixed(3,r,rem))
def sign(f):
    ls=[split(4,f,i) for i in range(4)]
    if any(l==r for l,r in ls):return 'redundant'
    if all(l&r==l for l,r in ls):return 'positive'
    if all(l&r in (l,r) for l,r in ls):return 'other_unate'
    return 'mixed'
if __name__=='__main__':
    perms=list(permutations(range(4)))
    counts=Counter()
    with open('audit.csv','w',newline='') as file:
        out=csv.writer(file);out.writerow('f type fixed16 adaptive16 fixed_nodes adaptive_nodes order'.split())
        for f in range(65536):
            t=sign(f);counts[t]+=1
            if t=='redundant':continue
            (c,k),o=min((top(f,o),o) for o in perms)
            a,j=adaptive(4,f)
            assert a<=c<=64
            out.writerow([f,t,c,a,k,j,''.join('abcd'[i] for i in o)])
    print(counts)

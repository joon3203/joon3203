"""Stress test at nonuniform priors. Integer weights, independent directions."""
from sweep import reaches
from functools import cache
import csv,itertools
def solve(g,p):
    n=len(g);N=1<<n;B=[1<<i for i in range(n)]
    y=[reaches(g,w) for w in range(N)]
    mass=[1]
    for v in p:mass=[x*(10-v) for x in mass]+[x*v for x in mass]
    pivot={b:[w for w in range(N) if not w&b and y[w]!=y[w|b]] for b in B}
    @cache
    def weight(S,z):
        if not S:return 1
        b=S&-S
        k=p[b.bit_length()-1]
        return (k if z&b else 10-k)*weight(S^b,z&~b)
    @cache
    def static(S):
        if S==N-1:return 0
        return min(sum(weight(S,z) for z in {w&S for w in pivot[b]})*10**(n-S.bit_count())+static(S|b) for b in B if not b&S)
    @cache
    def adapt(S,z):
        if S==N-1:return 0,y[z]
        costs=[]
        for b in B:
            if S&b:continue
            x,u=adapt(S|b,z);t,v=adapt(S|b,z|b)
            if u==v and u!=None:return 0,u
            costs.append(x+t)
        return min(costs)+weight(S,z)*10**(n-S.bit_count()),None
    result=static(0),adapt(0,0)[0]
    assert result[0]>=result[1]
    weight.cache_clear();static.cache_clear();adapt.cache_clear()
    return result
if __name__=='__main__':
    rows=list(csv.DictReader(open('structure.csv')))
    with open('bias.csv','w',newline='') as f:
        out=csv.writer(f);out.writerow(['edges','bidirectional','p','skip','adaptive','gap'])
        for r in rows:
            g=r['edges'].split();n=len(g)
            for p in [5,9,1]:
                x,y=solve(g,[p]*n)
                if p==5:assert x/10**n==float(r['skip']) and y/10**n==float(r['adaptive'])
                out.writerow([r['edges'],r['bidirectional'],p/10,x/10**n,y/10**n,(x-y)/10**n])
                if bool(r['bidirectional'])!=(x>y):print('exception',g,p,x,y)

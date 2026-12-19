"""Allow exactly one policy choice, immediately after the first direction."""
import csv
from functools import cache
from sweep import reaches
def switch(g):
    n=len(g); N=1<<n;B=[1<<i for i in range(n)]
    y=[reaches(g,w) for w in range(N)]
    piv={b:[w for w in range(N) if not w&b and y[w]!=y[w|b]] for b in B}
    def conditional(first,z):
        events={b:[w for w in piv[b] if w&first==z] for b in B}
        @cache
        def fixed(S):
            if S==N-1:return 0,()
            choices=[]
            for b in B:
                if b&S:continue
                count=len({w&S for w in events[b]})*(1<<(n-S.bit_count()))
                rest,path=fixed(S|b)
                choices.append((count+rest,(g[b.bit_length()-1],)+path))
            return min(choices)
        value,order=fixed(first)
        fixed.cache_clear()
        return value,' '.join(order)
    def check(b):
        v0,o0=conditional(b,0);v1,o1=conditional(b,b)
        return (1+(v0+v1)/N,g[b.bit_length()-1],o0,o1)
    return min(map(check,B))
if __name__=='__main__':
    with open('switch.csv','w',newline='') as f:
        out=csv.writer(f);out.writerow('edges skip adaptive once first reversed forward'.split())
        for r in csv.DictReader(open('structure.csv')):
            g=r['edges'].split()
            if not r['bidirectional']:continue
            result=switch(g)
            assert float(r['adaptive'])<=result[0]<=float(r['skip'])
            out.writerow([r['edges'],r['skip'],r['adaptive'],*result])

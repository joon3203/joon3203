from itertools import product
from functools import cache
from sweep import reaches
g=['AB','AC','BC','BE','CE']
N=32;y=[reaches(g,w) for w in range(N)]
B=[1,2,4,8,16]
def solve(c):
    @cache
    def rec(S,z):
        vals={y[w] for w in range(N) if w&S==z}
        if len(vals)==1:return 0
        return min(c[i]*2**(5-S.bit_count())+rec(S|b,z)+rec(S|b,z|b) for i,b in enumerate(B) if not S&b)
    @cache
    def fix(S):
        if S==31:return 0,()
        a=[]
        for i,b in enumerate(B):
            if S&b:continue
            count=len({w&S for w in range(N) if not w&b and y[w]!=y[w|b]})
            t,o=fix(S|b)
            a.append((c[i]*count*2**(5-S.bit_count())+t,(g[i],)+o))
        return min(a)
    f,o=fix(0);a=rec(0,0)
    return f/32,a/32,o
if __name__=='__main__':
    print(solve([1]*5))
    for m in range(2,10):
        found=False
        for c in product([1,m],repeat=5):
            x,yval,o=solve(c)
            if x==yval:
                print(c,x,yval,o);found=True;break
        if found:break

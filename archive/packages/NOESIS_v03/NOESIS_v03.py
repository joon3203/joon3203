"""Python 3.10+, no dependencies. 006 graph. Costs count direction inspections.
Bit 1 denotes the edge as listed, bit 0 its reverse. Independent priors.
"""
from itertools import product
from functools import cache
from fractions import Fraction as F
from collections import Counter
base=('DE','AB','BD','AC','CD')
def solve(edges=base,gate=F(1,2),cost=1):
    n=len(edges)
    worlds=list(product((0,1),repeat=n))
    truth={}
    for w in worlds:
        arcs=[e if v else e[::-1] for e,v in zip(edges,w)]
        s={'A'}
        for _ in range(4):
            s.update([y for x,y in arcs if x in s])
        truth[w]='E' in s
        # Independent countermodel check, A=true E=false.
        assert truth[w]==(not any(all(not m[x] or m[y] for x,y in arcs)
           for b in product((0,1),repeat=3) for m in [dict(zip('ABCDE',(1,*b,0)))]))
    @cache
    def label(state):
        vals={truth[w] for w in worlds if all(x==-1 or x==y for x,y in zip(state,w))}
        return vals.pop() if len(vals)==1 else None
    @cache
    def best(state):
        if label(state)!=None: return F(0),()
        values={}
        for i,x in enumerate(state):
            if x!=-1: continue
            p=gate if i==0 else F(1,2)
            a,b=(best(state[:i]+(z,)+state[i+1:])[0] for z in (0,1))
            values[i]=(cost if i==0 else 1)+(1-p)*a+p*b
        opt=min(values.values())
        return opt,tuple(i for i,t in values.items() if t==opt)
    root=(-1,)*n
    opt,first=best(root)
    def run(w,policy):
        state=root
        total=0
        while label(state)==None:
            i=best(state)[1][0] if policy=='optimal' else next(i for i in policy if state[i]<0)
            state=state[:i]+(w[i],)+state[i+1:]
            total+=cost if i==0 else 1
        assert label(state)==truth[w]
        return total
    def weight(w): return (gate if w[0] else 1-gate)/2**(n-1)
    assert sum(weight(w)*run(w,'optimal') for w in worlds)==opt
    def branch(w):
        a,b,c,d=w[1:5]
        return 1+a+(0 if a*b else 1+c)+cost*int(bool(a*b or c*d))
    if edges==base:
        print("branch then gate",sum(weight(w)*branch(w) for w in worlds),"gate then branch",cost+gate*F(21,8),"optimal histogram",Counter(run(w,"optimal") for w in worlds))
    cert=Counter()
    for w in worlds:
        k=min(sum(mask) for mask in worlds if label(tuple(v if keep else -1 for v,keep in zip(w,mask)))!=None)
        cert[truth[w],k]+=1
    fixed=sum(weight(w)*run(w,(*range(1,n),0)) for w in worlds)
    print(edges, 'p',gate,'cost',cost,'first',[edges[i] for i in first],
          'opt',opt,'fixed',fixed,'certificate',dict(cert))
    return opt,fixed
if __name__=='__main__':
    solve()
    solve(gate=F(99,100))
    solve(cost=4)
    solve(base+('BE',))
    solve(base+('BC',))

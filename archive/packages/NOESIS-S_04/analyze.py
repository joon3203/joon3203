"""Python 3.9+. Counts from Bago et al., TSE WP 1213, Table S2, standard trials."""
import csv
from pathlib import Path
from itertools import product
D=Path(__file__).resolve().parent
with (D/'table.csv').open() as f:
    rows=[(int(i),t,tuple(map(int,c))) for i,t,*c in list(csv.reader(f))[1:]]
def pool(R):return tuple(map(sum,zip(*(r[2] for r in R))))
assert pool(rows)==(2293,1931,445,412)
def net(r):return r[2][2]-r[2][3]
def report(R):
    s,p,x,y=pool(R); n=s+p+x+y
    groups=sorted({r[1] for r in R})
    print('N',n,'initialP',p+y,'finalP',p+x,'switch',x+y,'switch%',round(100*(x+y)/n,3),'netPP',round(100*(x-y)/n,3))
    g=[sum(net(r) for r in R if r[1]==t) for t in groups]
    for t in groups:
        a,b,c,d=pool([r for r in R if r[1]==t])
        print(t,a+b+c+d,c,d,round(100*(c-d)/(a+b+c+d),3))
    ceiling=max(sum(i*j for i,j in zip(g,v)) for v in product([0,1],repeat=len(g)))-max(0,x-y)
    assert ceiling==(sum(map(abs,g))-abs(x-y))//2
    print('in-sample excess vs best fixed:',ceiling)
    # Leave one whole study out, train within task on remaining studies. Ties choose first.
    selected=0
    for r in R:
        train=sum(net(k) for k in R if k[1]==r[1] and k!=r)
        print('held out',r[0],'train',train,'test',net(r),'pick','final' if train>0 else 'first')
        if train>0:selected+=net(r)
    print('LOSO selected P:',p+y+selected,'excess vs best fixed:',selected-max(0,x-y))
    print('P given either:',p+x+y)
report(rows)
print('omit study 1')
report(rows[1:])
print('stress tests')
report([r for r in rows if r[1]!='UG'])
report([(i,t,(p,s,y,x) if t=='UG' else (s,p,x,y)) for i,t,(s,p,x,y) in rows])
from fractions import Fraction as F
for R in [rows,rows[1:]]:
    n=sum(pool(R))
    base=sum(net(r) for r in R if r[1]!='UG')
    u=sum(net(r) for r in R if r[1]=='UG')
    w=F(u-base,2*u)
    print('threshold',w)
    for f in [0,F(1,2),w,1]:
        direct=sum((x-y)*((2*f-1) if t=='UG' else 1) for _,t,(_,_,x,y) in R)
        assert direct==base+(2*f-1)*u
        if f==w:assert not direct
        print(f,round(float(direct*100/n),4))

"""Python 3.9+, no packages. Constructed tables are not participant records."""
from itertools import product
from pathlib import Path
import csv
D=Path(__file__).resolve().parent
with (D/'table.csv').open() as f:
    rows={int(s):tuple(map(int,c)) for s,t,*c in list(csv.reader(f))[1:] if t=='UG'}
# Synthetic margins: initial rejection counts at offers 1,2,3,4
K={2:[151,122,92,63],6:[119,86,54,22]}
# A switch count of 25 at each offer is assumed within each study.
def cells(s,x):
    n=sum(rows[s])//4
    return [(n-i-a,i-(25-a),a,25-a) for i,a in zip(K[s],x)] # AA RR AR RA
def valid(s,x):
    C=cells(s,x)
    last=[r+a for _,r,a,_ in C]
    return (min(map(min,C))>=0 and all(i>j for i,j in zip(last,last[1:]))
            and tuple(map(sum,zip(*C)))==rows[s] and all(sum(c)==sum(rows[s])//4 for c in C))
def delta(x):return sum(i*(2*a-25) for i,a in enumerate(x,1))
def options(s):
    for t in product(range(26),repeat=3):
        q=rows[s][2]-sum(t)
        if 0<=q<=25 and valid(s,t+(q,)):yield t+(q,)
O={s:list(options(s)) for s in rows}
for s in rows:
    print('study',s,'feasible',len(O[s]),'min/max',min(map(delta,O[s])),max(map(delta,O[s])))
with (D/'synthetic.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['world','study','offer','AA','RR','AR','RA','initial_rejections','final_rejections','change_in_points_forgone'])
    for name,func in [('L',min),('H',max)]:
        total=0
        for s in rows:
            x=func(O[s],key=delta);total+=delta(x)
            for i,(aa,rr,ar,ra) in enumerate(cells(s,x),1):
                w.writerow([name,s,i,aa,rr,ar,ra,rr+ra,rr+ar,i*(ar-ra)])
            print(name,s,x,delta(x))
        print(name,'combined',total)
print('broad bounds ignoring all margins except transitions and offer range',116-84*4,116*4-84)

"""Run with Python 3.9+ and matplotlib. Counts transcribed from TSE WP 1213, Table S2."""
from fractions import Fraction as F
from pathlib import Path
import csv
import matplotlib as mpl
mpl.use('Agg')
import matplotlib.pyplot as plt
p=Path(__file__).resolve().parent
with (p/'table.csv').open() as f:
    R=[(int(i),t,tuple(map(int,c))) for i,t,*c in list(csv.reader(f))[1:]]
def stats(rows):
    tasks=['DG','UG','PG']
    n=[sum(sum(c) for _,t,c in rows if t==task) for task in tasks]
    d=[sum(c[2]-c[3] for _,t,c in rows if t==task) for task in tasks]
    return n,d
def calc(rows,equal,w):
    n,d=stats(rows)
    coeff=[1,2*w-1,1]
    return sum(F(di,3*ni if equal else sum(n))*m for di,ni,m in zip(d,n,coeff))
assert stats(R)==([2353,1384,1344],[82,32,-81])
assert calc(R,False,F(31,64))==0
assert max(calc(R,True,w) for w in [0,1])<0
with (p/'weights.csv').open('w',newline='') as f:
    out=csv.writer(f);out.writerow(['omitted_study','unit','delta_w0_pp','delta_w1_pp','zero_w','crosses_inside'])
    for omit in range(8):
        rows=[r for r in R if r[0]!=omit]
        for eq in [False,True]:
            x,y=[calc(rows,eq,w) for w in [0,1]]
            root=-x/(y-x)
            out.writerow([omit or 'none','game' if eq else 'trial',float(x*100),float(y*100),float(root),0<root<1])
mpl.rcParams.update({'font.family':'Liberation Sans','font.size':9,'pdf.fonttype':42,'axes.spines.top':False,'axes.spines.right':False,'axes.spines.left':False})
fig,ax=plt.subplots(figsize=(5.85,3.14));fig.subplots_adjust(left=.105,bottom=.22,right=.965,top=.875)
navy='#162F42';teal='#00685F';red='#983B21'
ax.set_xlim(-.045,1.045);ax.set_ylim(-1.85,.93)
ax.set_yticks([-1.5,-1,-.5,0,.5]);ax.set_xticks([0,.25,.5,.75,1])
ax.grid(axis='y',color='#DEE5E5',lw=.55);ax.axhline(0,color=navy,lw=.85)
for eq,c,mark,ls in [(False,teal,'o','-'),(True,red,'s','--')]:
    y=[float(calc(R,eq,w)*100) for w in [0,1]]
    ax.plot([0,1],y,ls,marker=mark,color=c,lw=1.8,ms=5)
    for j in [0,1]:
        ax.annotate(('%+.2f'%y[j]).replace('-','−'),(j,y[j]),xytext=((6 if j==0 else -5),(6 if j==0 else (-14 if eq else 4))),textcoords='offset points',ha='left' if j==0 else 'right',color=c,weight='bold')
ax.text(.12,.24,'Equal trials',color=teal,weight='bold')
ax.text(.47,-1.34,'Equal games',color=red,weight='bold')
ax.scatter([31/64],[0],facecolors='white',edgecolors=teal,s=25,zorder=4)
ax.annotate('w = 31/64',(31/64,0),xytext=(13,-20),textcoords='offset points',arrowprops={'arrowstyle':'-','color':navy},color=navy)
ax.text(0,1.055,'Final minus initial mean score  (points on a 0–100 scale)',transform=ax.transAxes,weight='bold',color=navy)
ax.tick_params(length=0,pad=5,colors=navy);ax.set_xlabel('Score for rejecting an unequal offer, w',labelpad=6,color=navy)
fig.savefig(p/'Fig1.pdf');fig.savefig(p/'Fig1.png',dpi=600)

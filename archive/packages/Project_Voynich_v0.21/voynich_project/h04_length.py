from collections import Counter,defaultdict
from pathlib import Path
import argparse, hashlib,json,math
from h04_context import A, smooth,fit,prob,events
from h04_second_split import run
from h04_third_control import extract

def fit_without_length(ws):
    one,two,position=[defaultdict(Counter) for _ in range(3)]
    for w in ws:
        for h,c,end in events(w,2):
            one[h[-1]][c]+=1
            if len(h)==2:two[h][c]+=1
            position[h,end][c]+=1
    return one,two,position

def p_without(t,h,c,end):
    one,two,position=t
    f=one.get(h[-1],{})
    p=(f.get(c,0)+1)/(sum(f.values())+A)
    if len(h)==2:p=smooth(two.get(h,{}),c,p)
    return p,smooth(position.get((h,end),{}),c,p)

def scores(tr,te):
    dt=fit((('', '', '', 'inner',w) for w in tr),2)
    et=fit_without_length(tr)
    n=0; logs=[0.,0.,0.,0.]
    for w in te:
        for h,c,e in events(w,2):
            v=(*prob(dt,len(w),h,c,e),*p_without(et,h,c,e))
            for i,x in enumerate(v): logs[i]-=math.log2(x)
            n+=1
    a,b,c,d=(x/n for x in logs)
    return dict(D=a-b,E=c-d,D_base=a,D_pos=b,E_base=c,E_pos=d,characters=n)
if __name__=='__main__':
    p=argparse.ArgumentParser()
    for k in ('zl','it','hist','eng','out'):p.add_argument(k,type=Path)
    a=p.parse_args()
    en,hsh=extract(a.eng)
    r=run(a.zl,a.it,a.hist,en,hsh,scores)
    r['plan_sha256']=hashlib.sha256((Path(__file__).parent/'reports/H04_LENGTH_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(r,indent=2)+'\n')

"""Paired attribution on identical matched token samples."""
from collections import Counter, defaultdict
from pathlib import Path
import argparse, hashlib, math, json
import h04_position as old
import h04_context as ctx
import h04_historical as hist

def scores(tr,te):
    oldbase, oldpos, _ = old.fit(('', '', '', 'inner',w) for w in tr)
    all_chars = Counter()
    nonfirst = defaultdict(Counter)
    pos = defaultdict(Counter)
    for w in tr:
        for h,c,end in ctx.events(w,2):
            all_chars[c]+=1
            nonfirst[len(w)][c]+=1
            pos[len(w),end][c]+=1
    tables=ctx.fit((('', '', '', 'inner',w) for w in tr),2)
    a=b=cgain=d=0.
    n=m=0
    for w in te:
        k=len(w)
        base=oldbase[k,'inner']
        for i,c in enumerate(w):
            fit=oldpos[k,'inner',old.position(i,k)]
            log=math.log2(((fit[c]+1)/(sum(fit.values())+ctx.A))/((base[c]+1)/(sum(base.values())+ctx.A)))
            a+=log
            n+=1
            if i:
                b+=log
                m+=1
        for h,c,end in ctx.events(w,2):
            p0=(all_chars[c]+1)/(sum(all_chars.values())+ctx.A)
            p=ctx.smooth(nonfirst[k],c,p0)
            q=ctx.smooth(pos[k,end],c,p)
            cgain+=math.log2(q/p)
            p,q=ctx.prob(tables,k,h,c,end)
            d+=math.log2(q/p)
    assert n-m==len(te)
    return dict(A=a/n,B=b/m,C=cgain/m,D=d/m,full_characters=n,matched_nonfirst_characters=m)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    for k in ('zl','it','hist','out'):p.add_argument(k,type=Path)
    a=p.parse_args()
    r=hist.run(a.zl,a.it,a.hist,scores)
    r['plan_sha256']=hashlib.sha256((Path(__file__).parent/'reports/H04_ATTRIBUTION_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(r,indent=2)+'\n')

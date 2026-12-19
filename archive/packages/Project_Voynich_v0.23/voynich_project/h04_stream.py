"""Predict boundaries in synthetic concatenations without observing word starts."""
import argparse,hashlib,json,math,random
from collections import Counter,defaultdict
from pathlib import Path

from h04_second_split import run
from h04_third_control import extract


def events(words,seed):
    ws=list(words); random.Random(seed).shuffle(ws)
    chars=''.join(ws)
    ends=set();n=0
    for w in ws:
        n+=len(w);ends.add(n-1)
    return [(a,b,i in ends) for i,(a,b) in enumerate(zip(chars,chars[1:]))]


def fit(rows):
    glob=Counter();left=defaultdict(Counter);pair=defaultdict(Counter)
    for a,b,y in rows:
        glob[y]+=1;left[a][y]+=1;pair[a,b][y]+=1
    return glob,left,pair


def probabilities(model,a,b):
    glob,left,pair=model
    g=(1+glob[True])/(2+sum(glob.values()))
    x=left.get(a,{});p=(16*g+x.get(True,0))/(16+sum(x.values()))
    x=pair.get((a,b),{});q=(16*p+x.get(True,0))/(16+sum(x.values()))
    return g,p,q


def scores(tr,te):
    model=fit(events(tr,811));hold=events(te,812)
    data=[(y,probabilities(model,a,b)) for a,b,y in hold]
    n=len(data)
    out={}
    for i,k in enumerate(('constant','left','pair')):
        loss=sum(-math.log2(ps[i] if y else 1-ps[i]) for y,ps in data)/n
        tp=sum(y and ps[i]>=.5 for y,ps in data)
        positives=sum(ps[i]>=.5 for _,ps in data); actual=sum(y for y,_ in data)
        out[k]=dict(loss=loss,precision=tp/positives if positives else 0,recall=tp/actual if actual else 0,
                    f1=2*tp/(positives+actual) if positives+actual else 0)
    return dict(n=n,actual=sum(y for y,_ in data),gain=out['left']['loss']-out['pair']['loss'],**out)


if __name__=='__main__':
    p=argparse.ArgumentParser()
    for k in ('zl','it','hist','eng','out'):p.add_argument(k,type=Path)
    a=p.parse_args()
    en,sh=extract(a.eng);r=run(a.zl,a.it,a.hist,en,sh,scores)
    r['plan_sha256']=hashlib.sha256((Path(__file__).parent/'reports/H04_STREAM_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(r,indent=2)+'\n')

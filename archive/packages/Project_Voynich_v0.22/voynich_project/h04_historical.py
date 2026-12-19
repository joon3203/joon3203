from collections import defaultdict
from statistics import mean
from pathlib import Path
import argparse, hashlib, json, random
from h04_position import fit, gain_score,gather
from historical_controls import extract

def buckets(ws,drop_q):
    b=defaultdict(list)
    for w in ws:
        if 3<=len(w)<=10 and not (drop_q and 'q' in w):
            b[len(w)].append(w)
    return b

def flatten(xs):
    return [w for p in xs for w in p]

def match(groups,cap):
    return {i:min(cap,*(len(b.get(i,[])) for b in groups)) for i in range(3,11)}

def prediction(tr,te):
    a,b,_=fit(('', '', '', 'inner',w) for w in tr)
    return sum(gain_score(w,'inner',a,b) for w in te)/sum(map(len,te))

def compare(sources,d,predict=prediction):
    splits={k:(buckets(x,d),buckets(y,d)) for k,(x,y) in sources.items()}
    tr_budget=match([x for x,y in splits.values()],450)
    te_budget=match([y for x,y in splits.values()],200)
    def draw(b,g,seed):
        r=random.Random(seed)
        return [w for n,count in g.items() if count for w in r.sample(b[n],count)]
    return {'train_by_length':tr_budget,'test_by_length':te_budget,
            'scores':{k:[predict(draw(x,tr_budget,i),draw(y,te_budget,i+1900))
                         for i in range(7500,7512)] for k,(x,y) in splits.items()}}

def run(zl,it,hist,predict=prediction):
    docs={k:extract(hist/f'decam_{k}.html','it') for k in ('prima','seconda','terza','quarta')}
    latin,la_hash=extract(hist/'kempis.html','la')
    if len(latin)!=120:raise ValueError('Latin document structure changed')
    raw={k:p.read_bytes() for k,p in [('ZL3b',zl),('IT2a',it)]}
    voc={k:list(gather(r)) for k,r in raw.items()}
    out={'source_sha256':{**{k:hashlib.sha256(v).hexdigest() for k,v in raw.items()},
                          **{k:x[1] for k,x in docs.items()},'kempis':la_hash},
         'cases':{}}
    for hand in '123':
        sources={'Italian':(flatten([p for k,(ps,_) in docs.items() if k!='prima' for p in ps]),flatten(docs['prima'][0])),
                 'Latin':(flatten(latin[:60]),flatten(latin[60:]))}
        for k,r in voc.items():
            sources[k]=([w for _,h,s,p,w in r if s=='train' and h!=hand and p=='inner'],
                        [w for _,h,s,p,w in r if s=='holdout' and h==hand and p=='inner'])
        out['cases'][hand]={name:compare(sources,d,predict) for name,d in [('exclude_q',True),('all',False)]}
    return out

if __name__=='__main__':
    p=argparse.ArgumentParser()
    for k in ('zl','it','hist','out'):p.add_argument(k,type=Path)
    a=p.parse_args()
    r=run(a.zl,a.it,a.hist)
    r['plan_sha256']=hashlib.sha256((Path(__file__).parent/'reports/H04_HISTORICAL_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(r,indent=2)+'\n')

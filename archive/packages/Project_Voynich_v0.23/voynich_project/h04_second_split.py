"""No old holdout folio is used on either side of the new split."""
import argparse, hashlib,json,math
from pathlib import Path
from h04_position import gather
from h04_historical import compare,flatten
from historical_controls import extract
from h04_attribution import scores

def choose(folios):
    return set(sorted(set(folios),key=lambda f:hashlib.sha256(('voynich-v016-fresh:'+f).encode()).digest())[:math.ceil(len(set(folios))/4)])

def split(rows,h,test):
    tr=[(f,w) for f,hand,s,r,w in rows if s=='train' and hand!=h and r=='inner' and f not in test]
    te=[(f,w) for f,hand,s,r,w in rows if s=='train' and hand==h and r=='inner' and f in test]
    assert not {f for f,w in tr}&{f for f,w in te}
    return tr,te

def run(zl,it,hist, extra=None, extra_hash=None, predict=scores, compare_fn=compare):
    docs={k:extract(hist/f'decam_{k}.html','it') for k in ('prima','seconda','terza','quarta')}
    latin,la=extract(hist/'kempis.html','la')
    assert len(latin)==120
    raw={k:p.read_bytes() for k,p in [('ZL3b',zl),('IT2a',it)]}
    rows={k:list(gather(v,True)) for k,v in raw.items()}
    out=dict(source_sha256={**{k:hashlib.sha256(v).hexdigest() for k,v in raw.items()},**{k:v[1] for k,v in docs.items()},'kempis':la},cases={})
    if extra_hash is not None:out['source_sha256']['mande_cotton']=extra_hash
    for h in '123':
        sets=[{f for f,hand,s,r,w in rr if hand==h and s=='train' and r=='inner'} for rr in rows.values()]
        test=choose(set.intersection(*sets))
        src={'Italian':(flatten([p for k,(ps,_) in docs.items() if k!='prima' for p in ps]),flatten(docs['prima'][0])),
             'Latin':(flatten(latin[:60]),flatten(latin[60:]))}
        if extra is not None:src["English_1900"]=extra
        stats={}
        for k,rr in rows.items():
            a,b=split(rr,h,test)
            old={f for f,_,s,_,_ in rr if s=='holdout'}
            assert not ({f for f,w in a}|{f for f,w in b})&old
            src[k]=([w for f,w in a],[w for f,w in b])
            stats[k]=dict(train_folios=len({f for f,w in a}),test_folios=len({f for f,w in b}),train_words=len(a),test_words=len(b))
        out['cases'][h]=dict(test_folios=sorted(test),counts=stats,matched=compare_fn(src,True,predict))
    return out
if __name__=='__main__':
    p=argparse.ArgumentParser()
    for k in ('zl','it','hist','out'):p.add_argument(k,type=Path)
    a=p.parse_args()
    s=run(a.zl,a.it,a.hist)
    s['plan_sha256']=hashlib.sha256((Path(__file__).parent/'reports/H04_SECOND_SPLIT_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(s,indent=2)+'\n')

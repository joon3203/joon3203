"""Re-run the matched historical comparison with the fixed order-two model."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import h04_context as context
import h04_historical as historical

def prediction(train,test):
    tables=context.fit((('', '', '', 'inner',w) for w in train),2)
    total=0.
    size=0
    for w in test:
        for h,c,e in context.events(w,2):
            p,q=context.prob(tables,len(w),h,c,e)
            total+=math.log2(q/p)
            size+=1
    return total/size

if __name__=='__main__':
    p=argparse.ArgumentParser()
    for key in ('zl','it','hist','out'):
        p.add_argument(key,type=Path)
    a=p.parse_args()
    r=historical.run(a.zl,a.it,a.hist,prediction)
    r['plan_sha256']=hashlib.sha256((Path(__file__).parent/'reports/H04_CONTEXT_HISTORICAL_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(r,indent=2)+'\n')

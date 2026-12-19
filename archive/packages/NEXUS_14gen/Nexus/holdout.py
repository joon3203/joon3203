"""Frozen multi-opponent evaluation on untouched seeds."""
import argparse,json,time
from pathlib import Path
import numpy as np
from evolve import evaluate,save
from policy import DEFAULT,Net

def compare(path,out,seed,count):
    data=json.loads(Path(path).read_text())
    params=tuple(data['params'])
    net=Net()
    summary=dict(seed=seed,count=count,params=params,opponents={})
    rng=np.random.default_rng(seed)
    started=time.perf_counter()
    for depth in [0,1,3,4]:
        rows=[]
        for k in range(seed,seed+count):
            base=evaluate(net,DEFAULT,[k],[(depth,DEFAULT)])
            new=evaluate(net,params,[k],[(depth,DEFAULT)])
            rows.append([base['means'],new['means']])
        x=np.array(rows)
        diff=x[:,1,1]-x[:,0,1]
        ci=np.percentile(rng.choice(diff,(5000,count)).mean(1),[2.5,97.5]).tolist()
        r=dict(baseline=x[:,0].mean(axis=0).tolist(),candidate=x[:,1].mean(axis=0).tolist(),
               delta=float(diff.mean()),ci=ci,
               wld=[[int((x[:,i,0]==j).sum()) for j in (1,0,-1)] for i in (0,1)])
        print(depth,r,flush=True)
        summary['opponents'][str(depth)]=dict(**r,rows=rows)
        summary['elapsed']=time.perf_counter()-started
        save(Path(out),summary)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--weights',default='search/candidate.json')
    p.add_argument('--out',default='holdout.json')
    p.add_argument('--seed',type=int,default=800000)
    p.add_argument('--count',type=int,default=100)
    a=p.parse_args()
    if a.count<1: p.error('positive count required')
    compare(a.weights,a.out,a.seed,a.count)

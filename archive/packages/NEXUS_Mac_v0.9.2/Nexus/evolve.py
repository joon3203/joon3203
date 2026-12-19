"""Time-bounded cross-entropy search against a frozen pool. Resume from log."""
import argparse, json, time
from pathlib import Path
import numpy as np
from policy import Net, DEFAULT
from nexus import play

BOUNDS=np.array([[5,35],[120,350],[1,7],[.35,1.9],[.05,.95],[.01,.6],[0,8],[.5,1.]])
def evaluate(net,p,seeds,opponents,ticks=180):
    scores=[]
    for seed in seeds:
        for depth,opp in opponents:
            s=seed%2
            row,_,_=play(net,seed,[3,depth][::1-2*s],ticks,params=[p,opp][::1-2*s])
            delta=row['points'][s]-row['points'][1-s]
            scores.append([row['result']*(1-2*s),delta,
                           row['cs'][s],row['kills'][s],row['tower_damage'][s]])
    m=np.mean(scores,axis=0)
    return dict(utility=float(12*m[0]+m[1]),wld=[sum(r[0]==k for r in scores) for k in (1,0,-1)],
                means=m.tolist(),games=len(scores),params=list(p))

def save(path,data):
    tmp=path.with_suffix('.tmp')
    tmp.write_text(json.dumps(data,indent=2))
    tmp.replace(path)

def search(folder,seconds,gens,size,seed_count):
    net=Net()
    deadline=time.monotonic()+seconds
    folder.mkdir(exist_ok=True,parents=True)
    log=folder/'progress.json'
    state=json.loads(log.read_text()) if log.exists() else dict(history=[],params=list(DEFAULT))
    center=np.array(state['params'])
    for g in range(len(state['history']),gens):
        rng=np.random.default_rng(3070+g)
        scale=(BOUNDS[:,1]-BOUNDS[:,0])*(.22/(1+g%10*.35))
        candidates=[center,np.array(DEFAULT)]
        for j in range(size-2):
            p=rng.normal(center,scale) if j%4 else rng.uniform(*BOUNDS.T)
            candidates.append(np.clip(p,*BOUNDS.T))
        pool=[(0,DEFAULT),(1,DEFAULT),(3,DEFAULT),(3,tuple(center))]
        if np.allclose(center,DEFAULT): pool.pop()
        start=10000+g*seed_count
        trials=[]
        for p in candidates:
            if time.monotonic()>=deadline: return
            r=evaluate(net,tuple(p),range(start,start+seed_count),pool)
            trials.append(r)
            save(folder/'current.json',dict(generation=g,trials=trials))
        ranking=sorted(trials,key=lambda r:r['utility'],reverse=True)
        proposal=ranking[0]['params']
        validation=range(200000+g*12,200000+g*12+12)
        a,b=[evaluate(net,p,validation,pool) for p in (center,proposal)]
        if b['utility']>a['utility']: center=np.array(proposal)
        state['history'].append(dict(g=g,train_seed=start,train_count=seed_count,
            trials=trials,incumbent=a,proposal=b,adopted=b['utility']>a['utility']))
        state['params']=center.tolist()
        save(log,state)
        save(folder/'candidate.json',dict(params=state['params'],generation=g))
        print(g,a['utility'],b['utility'],state['params'],flush=True)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--out',type=Path,default=Path('search'))
    p.add_argument('--seconds',type=int,default=300)
    p.add_argument('--gens',type=int,default=100)
    p.add_argument('--size',type=int,default=8)
    p.add_argument('--seeds',type=int,default=6)
    a=p.parse_args()
    if min(a.seconds,a.gens,a.seeds)<1 or a.size<3: p.error('invalid search size')
    search(a.out,a.seconds,a.gens,a.size,a.seeds)

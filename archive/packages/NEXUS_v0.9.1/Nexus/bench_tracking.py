"""Reproducible motion stress test, with known identity and future positions."""
import random,time,json
import numpy as np
from tracking import Tracker

def run(seed=440,n=40):
    rng=random.Random(seed)
    errors=[]
    baseline=[]
    switches=links=0
    lat=[]
    for trial in range(n):
        tracker=Tracker()
        old={}
        truth=[]
        units=[[rng.randint(100,850),rng.randint(60,400),rng.randint(-9,9),rng.randint(-5,5)] for _ in range(10)]
        for t in range(103):
            truth.append([(u[0],u[1]) for u in units])
            for u in units:
                for j,edge in enumerate((930,500)):
                    if rng.random()<.035: u[j+2]=rng.randint(-8,8)
                    if not 10<=u[j]+u[j+2]<=edge: u[j+2]*=-1
                    u[j]+=u[j+2]
        for t in range(100):
            pairs=[(i,dict(color=('red','blue')[i%2],box=[x+rng.randint(-1,1),y+rng.randint(-1,1),32,4]))
                    for i,(x,y) in enumerate(truth[t]) if rng.random()>.12]
            rng.shuffle(pairs)
            start=time.perf_counter_ns()
            tracker.update([d for i,d in pairs],32)
            lat.append((time.perf_counter_ns()-start)/1e6)
            for i,d in pairs:
                if i in old:
                    links+=1
                    switches+=old[i]!=d['id']
                old[i]=d['id']
                if d['age']>=2:
                    actual=np.array([truth[t+k][i] for k in range(1,4)])
                    errors.append(np.linalg.norm(actual-d['forecast'],axis=1))
                    baseline.append(np.linalg.norm(actual-d['box'][:2],axis=1))
    return dict(seed=seed,scenes=n,frames=len(lat),links=links,identity_changes=switches,
                samples=len(errors),mean_error_px=np.mean(errors,axis=0).tolist(),
                stationary_error_px=np.mean(baseline,axis=0).tolist(),
                update_ms_p50_p95=np.percentile(lat,[50,95]).tolist())
if __name__=='__main__': print(json.dumps(run(),indent=2))

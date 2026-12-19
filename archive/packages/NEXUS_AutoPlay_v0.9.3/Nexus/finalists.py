"""Retest adopted policies on a stable validation pool before final holdout.
Only completed generations are consumed. Each row can be resumed independently.
"""
import argparse,json,time
from pathlib import Path
from policy import DEFAULT,Net
from evolve import evaluate,save

def sweep(log,out,count,watch):
    path=Path(out)
    db=json.loads(path.read_text()) if path.exists() else dict(seed=600000,count=count,rows=[])
    if db['count']!=count: raise ValueError('Choose a new output for another validation size')
    net=Net()
    deadline=time.monotonic()+watch
    while True:
        progress=json.loads(Path(log).read_text())
        options=[(-1,list(DEFAULT))]+[(r['g'],r['proposal']['params']) for r in progress['history'] if r['adopted']]
        for g,params in options:
            if any(r['params']==params for r in db['rows']): continue
            record=evaluate(net,params,range(db['seed'],db['seed']+count),[(d,DEFAULT) for d in (0,1,3,4)])
            record['generation']=g
            db['rows'].append(record)
            best=max(db['rows'],key=lambda r:r['utility'])
            db.update(params=best['params'],best_generation=best['generation'])
            save(path,db)
            print(g,record['utility'],record['wld'],'best',best['generation'],flush=True)
        if time.monotonic()>=deadline: return
        time.sleep(min(60,max(0,deadline-time.monotonic())))

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--log',default='search/progress.json')
    p.add_argument('--out',default='finalists.json')
    p.add_argument('--count',type=int,default=48)
    p.add_argument('--watch',type=int,default=0)
    a=p.parse_args()
    if a.count<1: p.error('positive count required')
    sweep(a.log,a.out,a.count,a.watch)

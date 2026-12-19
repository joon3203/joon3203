import argparse,json,platform,time
from pathlib import Path
import numpy as np
from arena import World
from policy import Agent,Net,DEFAULT
from strategy import Strategy

def snapshot(w,agents,actions):
    return dict(t=w.t,x=w.x.copy(),hp=w.hp.copy(),cs=w.cs.copy(),kills=w.kills.copy(),
                shot=w.incoming.copy(),mode=[b.mode for b in agents],a=actions,
                forecast=agents[0].trace)

def play(net,seed,depths,ticks,record=False,llm=None,params=(DEFAULT,DEFAULT)):
    w=World(seed)
    agents=[Agent(s,net,d,llm if s==0 else None,params[s]) for s,d in enumerate(depths)]
    times=[[],[]]
    frames=[]
    hits=[0,0]
    n=[0,0]
    for t in range(ticks):
        start=time.perf_counter()
        f=w.frame()
        actions=[]
        for s,b in enumerate(agents):
            now=time.perf_counter_ns()
            actions.append(b.act(f))
            times[s].append((time.perf_counter_ns()-now)/1e6)
        for s,b in enumerate(agents):
            if b.trace:
                hits[s]+=b.trace[0][1]==actions[1-s]
                n[s]+=1
        if record: frames.append(snapshot(w,agents,actions))
        w.step(actions)
        if not min(w.hp[1],w.hp[5]): break
        if llm: time.sleep(max(0,.25-(time.perf_counter()-start)))
    if record: frames.append(snapshot(w,agents,[6,6]))
    points=[w.score(s) for s in range(2)]
    delta=(w.hp[1]-w.hp[5]) if not min(w.hp[1],w.hp[5]) else points[0]-points[1]
    return dict(seed=seed,depths=depths,ticks=w.t,points=points,cs=w.cs,kills=w.kills,
                tower_damage=[100-w.hp[5],100-w.hp[1]],dodges=w.dodges,
                result=int(np.sign(delta)),correct=hits,predictions=n),times,frames

def bench(net,args):
    rows=[]
    timings=[[],[]]
    totals=[[],[]]
    outcomes=[]
    play(net,0,[args.depth,args.opponent_depth],30)
    start=time.perf_counter()
    for seed in range(args.seed,args.seed+args.pairs):
        for s in (0,1):
            row,times,_=play(net,seed,[args.depth,args.opponent_depth][::1-2*s],args.ticks)
            rows.append(row)
            outcomes.append(row['result']*(1-2*s))
            for j in (0,1):
                k=j^s
                timings[j].extend(times[k])
                totals[j].append([row[m][k] for m in ('points','cs','kills','tower_damage','dodges')])
    summary=dict(host=platform.platform(),python=platform.python_version(),numpy=np.__version__,
                 backend=args.backend,elapsed_sec=round(time.perf_counter()-start,3),
                 wins_draws_losses=[outcomes.count(x) for x in (1,0,-1)],
                 prediction_accuracy=sum(r["correct"][i%2] for i,r in enumerate(rows))/sum(r['ticks'] for r in rows),
                 paired_seeds=args.pairs,depth=args.depth,tick_limit=args.ticks)
    summary["opponent_depth"]=args.opponent_depth
    for j,key in enumerate(("predictive","reactive" if not args.opponent_depth else "opponent")):
        summary[key]=dict(zip(('points','cs','kills','tower_damage','dodges'),np.mean(totals[j],0).round(3).tolist()))
        summary[key]['latency_ms_p50_p95_p99']=np.percentile(timings[j],[50,95,99]).round(4).tolist()
    print(json.dumps(summary,indent=2))
    Path(args.out or 'benchmark.json').write_text(json.dumps(dict(summary=summary,games=rows),indent=2))

def main():
    p=argparse.ArgumentParser()
    p.add_argument('command',choices=['play','bench'])
    p.add_argument('--seed',type=int,default=100)
    p.add_argument('--pairs',type=int,default=20)
    p.add_argument('--ticks',type=int,default=180)
    p.add_argument('--depth',type=int,default=3)
    p.add_argument('--opponent-depth',type=int,default=0)
    p.add_argument('--backend',choices=['numpy','torch','mlx'],default='numpy')
    p.add_argument('--model')
    p.add_argument('--weights',help='JSON file with params for the blue agent in play mode')
    p.add_argument('--out')
    a=p.parse_args()
    if not (1<=a.ticks<=500 and a.depth>=3 and a.pairs>0 and a.opponent_depth>=0):
        p.error('ticks 1..500, depth >=3, pairs >0, opponent depth >=0')
    net=Net(a.backend)
    params=DEFAULT
    if a.weights:
        if a.command!='play': p.error('--weights requires play')
        params=tuple(map(float,json.loads(Path(a.weights).read_text())['params']))
        if len(params)!=8 or not np.isfinite(params).all(): p.error('invalid weights')
    if a.command=='bench':
        if a.model: p.error('Use play for asynchronous LLM runs')
        return bench(net,a)
    llm=Strategy(a.model) if a.model else None
    try:
        row,_,frames=play(net,a.seed,[a.depth,a.opponent_depth],a.ticks,True,llm,(params,DEFAULT))
    finally:
        if llm:
            llm.close()
            print('LLM accepted/rejected',llm.accepted,llm.rejected)
    print(row)
    html=Path(__file__).with_name('viewer.html').read_text()
    Path(a.out or 'replay.html').write_text(html.replace('__DATA__',json.dumps(dict(row=row,frames=frames))))
if __name__=='__main__': main()

"""Offline 2D drill. Read only BGR frames, collect moving targets and evade hazards."""
import argparse,json,math,random,time
from pathlib import Path
import numpy as np
import cv2
from vision import detect,Tracker

W,H=640,360
COLORS=dict(red=(20,30,240),blue=(230,100,20),green=(20,230,30))
MOVES=np.array([(0.,0.)]+[(round(9*math.cos(i*math.pi/4)),round(9*math.sin(i*math.pi/4))) for i in range(8)])
LO=np.array([45,45])
HI=np.array([595,265])

class Field:
    def __init__(self,seed):
        self.rngs=[random.Random(8*seed+i) for i in range(8)]
        self.pos=np.array([320.,155.])
        self.units=[]
        self.cs=self.hits=0
        for i in range(8): self.spawn(i)
    def spawn(self,i):
        rng=self.rngs[i]
        x=rng.choice((26,614))
        u=[x,rng.randrange(55,260),(1 if x==26 else -1)*rng.randint(4,10),rng.randint(-3,3)]
        if i<len(self.units): self.units[i]=u
        else: self.units.append(u)
    def frame(self):
        f=np.zeros((H,W,3),np.uint8)
        for i,(x,y,_,_) in enumerate(self.units):
            self.draw(f,x,y,'blue' if i<3 else 'red')
        self.draw(f,*self.pos.astype(int),'green')
        return f
    @staticmethod
    def draw(f,x,y,c):
        f[y-2:y+2,x-12:x+12]=COLORS[c]
    def step(self,a):
        self.pos=np.clip(self.pos+MOVES[a],LO,HI)
        for i,u in enumerate(self.units):
            u[0]+=u[2]
            if not 34<=u[1]+u[3]<=275: u[3]*=-1
            u[1]+=u[3]
            if not 15<=u[0]<=625:
                self.spawn(i)
            elif math.hypot(u[0]-self.pos[0],u[1]-self.pos[1])<=(18 if i<3 else 25):
                if i<3: self.cs+=1
                else: self.hits+=1
                self.spawn(i)

class Pilot:
    def __init__(self,predict=True,weight=180,margin=36):
        self.tracker=Tracker()
        self.predict=predict
        self.weight=weight
        self.margin=margin
        self.missed=0
    def act(self,frame):
        bars=self.tracker.update(detect(frame),26)
        hero=next((d for d in bars if d['color']=='green'),None)
        if not hero:
            self.missed+=1
            return 0
        return self.choose(hero,bars)
    def choose(self,hero,bars):
        origin=np.array(hero['box'][:2])+[12,2]
        horizon=3 if self.predict else 1
        own=np.clip(origin+MOVES[:,None,:]*np.arange(1,horizon+1)[None,:,None],LO,HI)
        farm=np.full((len(MOVES),horizon),800.)
        risk=np.zeros_like(farm)
        for d in bars:
            if d['color']=='green': continue
            pts=np.array(d['forecast'] if self.predict else [d['box'][:2]])+[12,2]
            dist=np.sqrt(((own-pts)**2).sum(axis=2))
            if d['color']=='blue':
                farm=np.minimum(farm,np.where(dist<=18,-32,dist))
            else:
                risk+=np.maximum(0,1-dist/self.margin)*self.weight+(dist<=25)*self.weight
        return int(np.argmin((farm+risk).sum(axis=1)))

def episode(seed,predict,ticks,video=None,**kwargs):
    field=Field(seed)
    pilot=Pilot(predict,**kwargs)
    latency=[]
    for t in range(ticks):
        img=field.frame()
        start=time.perf_counter_ns()
        a=pilot.act(img)
        latency.append((time.perf_counter_ns()-start)/1e6)
        if video is not None:
            x,y=field.pos.astype(int)
            cv2.circle(img,(x,y),12,(220,220,220),1)
            for tr in pilot.tracker.active.values():
                if tr['frame']!=t or tr['color']=='green': continue
                for px,py in tr['forecast']:
                    cv2.circle(img,(round(px)+12,round(py)+2),2,COLORS[tr['color']],-1)
            cv2.putText(img,f'NEXUS 2D    t {t}    collected {field.cs}    hits {field.hits}',(22,330),0,.6,(230,230,230),1)
            video.write(img)
        field.step(a)
    return dict(seed=seed,cs=field.cs,hits=field.hits,score=field.cs-3*field.hits,
                missing=pilot.missed),latency

def bench(seed=1000,pairs=12,ticks=180,**kwargs):
    result={}
    for predict,name in [(False,'reactive'),(True,'predictive')]:
        rows=[]
        times=[]
        for s in range(seed,seed+pairs):
            r,l=episode(s,predict,ticks,**kwargs)
            rows.append(r)
            times.extend(l)
        result[name]=dict(mean={k:float(np.mean([r[k] for r in rows])) for k in ('cs','hits','score','missing')},
                          latency_ms=np.percentile(times,[50,95,99]).tolist(),games=rows)
        print(name,result[name]['mean'],result[name]['latency_ms'],flush=True)
    return dict(ticks=ticks,seed=seed,pairs=pairs,**result)

if __name__=='__main__':
    cv2.setNumThreads(1)
    p=argparse.ArgumentParser()
    p.add_argument('--seed',type=int,default=1000)
    p.add_argument('--pairs',type=int,default=12)
    p.add_argument('--ticks',type=int,default=180)
    p.add_argument('--out',default='drill.json')
    p.add_argument('--video')
    a=p.parse_args()
    if min(a.ticks,a.pairs)<1: p.error('positive ticks and pairs required')
    if a.video:
        video=cv2.VideoWriter(a.video,cv2.VideoWriter_fourcc(*'mp4v'),15,(W,H))
        if not video.isOpened(): raise RuntimeError('video encoder unavailable')
        try: print(episode(a.seed,True,a.ticks,video)[0])
        finally: video.release()
    Path(a.out).write_text(json.dumps(bench(a.seed,a.pairs,a.ticks),indent=2))

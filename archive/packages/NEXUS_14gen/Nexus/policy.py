from pathlib import Path
import numpy as np
from arena import BASE,DIR,observe

WEIGHTS=Path(__file__).with_name('tactics.npz')
MODES=('freeze','push','pressure','reset')

def features(w,s):
    i,e=4*s,4*(1-s)
    p=w.x[i]
    mobs=w.targets(s,p,15)
    danger=abs(p-BASE[1-s])
    return [w.hp[i]/100,w.hp[e]/100,abs(p-w.x[e])/100,w.incoming[s],
            float(not w.cd[s]),min((w.hp[j] for j in mobs),default=50)/50,
            danger/100, float(bool(w.targets(1-s,BASE[1-s],18))),
            abs(p-BASE[s])/100, float(bool(mobs))]

def teacher(f):
    hp,enemy,gap,shot,ready,mob,dist,cover,home,near=f
    if shot: return 5
    if hp<.32: return 1 if home>.06 else 6
    if dist<=.18 and not cover: return 1
    if gap<=.27 and ready: return 4
    if mob<=.22: return 2
    if gap<=.16: return 3 if hp+.18>=enemy else 1
    if near or dist<=.14: return 2
    return 0

class Net:
    def __init__(self,backend='numpy'):
        with np.load(WEIGHTS) as z:
            self.w=[z[k] for k in ('a','b','c','d')]
        self.backend=backend
        if backend=='torch':
            import torch
            self.w=list(map(torch.from_numpy,self.w))
        elif backend=='mlx':
            import mlx.core as mx
            self.w=list(map(mx.array,self.w))

    def __call__(self,f):
        a,b,c,d=self.w
        if self.backend=='torch':
            import torch
            return (torch.relu(torch.tensor(f,dtype=torch.float32)@a+b)@c+d).numpy()
        if self.backend=='mlx':
            import mlx.core as mx
            return np.asarray(mx.maximum(mx.array(f,dtype=mx.float32)@a+b,0)@c+d)
        return np.maximum(np.array(f,dtype=np.float32)@a+b,0)@c+d

def macro(w,s):
    i=4*s
    if w.hp[i]<35: return 'reset'
    if w.hp[4-i]<48: return 'pressure'
    if w.cs[s]>w.cs[1-s] and w.t<10: return 'freeze'
    return 'push'

def tactical(w,s,net,mode):
    f=features(w,s)
    a=int(net(f).argmax())
    if f[3]: return 5
    if f[6]<=.14 and f[7] and mode=="push": return 2
    if mode=='reset' and f[0]<.65: return 1 if f[8]>.06 else 6
    if mode=='freeze' and a==2 and .22<f[5]<1: return 6
    if mode=='pressure' and f[2]<=.16 and f[0]>.4: return 3
    return a

DEFAULT=(15.,190.,3.,.8,.42,.22,2.5,.82)

def value(w,s,mode,params=DEFAULT):
    cs,kill,tower,health,units,advance,_,_=params
    i,e=4*s,4*(1-s)
    hp=w.hp[i]-w.hp[e]
    wave=sum(w.hp[i+2:i+4])-sum(w.hp[e+2:e+4])
    pos=DIR[s]*(w.x[i]-BASE[s])
    return (cs*(w.cs[s]-w.cs[1-s])+kill*(w.kills[s]-w.kills[1-s])
            +tower*(w.hp[i+1]-w.hp[e+1])+hp*(1.3 if mode=='pressure' else health)
            +wave*(units if mode=='push' else .08)+pos*(advance if mode!='freeze' else -.1)
            +(.65*w.hp[i] if mode=='reset' else 0)
            +300*((w.hp[e+1]==0)-(w.hp[i+1]==0)))

class Agent:
    def __init__(self,s,net,depth=3,strategist=None,params=DEFAULT):
        self.params=params
        self.s,self.net,self.depth,self.llm=s,net,depth,strategist
        self.tick=0
        self.mode='push'
        self.trace=[]

    def act(self,rgb):
        w=observe(rgb)
        s=self.s
        if self.tick%10==0:
            self.mode=macro(w,s)
            if self.llm: self.llm.request(w,s)
        if self.llm: self.mode=self.llm.poll(self.mode)
        self.tick+=1
        prior=tactical(w,s,self.net,self.mode)
        if not self.depth: return prior
        # Receding horizon: branch on our first action, predict responses
        # with the shared behavioral model and replan on the next RGB frame.
        foe=tactical(w,1-s,self.net,macro(w,1-s))
        before=value(w,s,self.mode,self.params)
        options=[]
        for first in dict.fromkeys([prior,0,1,2,3,4,5 if w.incoming[s] else 6]):
            v=w.copy()
            score=self.params[6]*(first==prior)
            path=[]
            for k in range(self.depth):
                a=first if k==0 else tactical(v,s,self.net,self.mode)
                b=foe if k==0 else tactical(v,1-s,self.net,macro(v,1-s))
                v.step((a,b) if s==0 else (b,a))
                path.append((a,b,v.hp[s*4],v.hp[4-s*4]))
                score+=(value(v,s,self.mode,self.params)-before)*(self.params[7]**k)
                if not min(v.hp[1],v.hp[5]): break
            options.append((score,first,path))
        _,action,self.trace=max(options,key=lambda opt:opt[0])
        return action

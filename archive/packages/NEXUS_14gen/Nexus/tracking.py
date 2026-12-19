"""Online image-plane tracking. Never looks ahead in the input video."""
from math import hypot
import numpy as np
from scipy.optimize import linear_sum_assignment

class Tracker:
    def __init__(self,max_gap=3):
        self.active={}
        self.uid=0
        self.frame=-1
        self.max_gap=max_gap

    def update(self,dets,radius):
        self.frame+=1
        tracks=list(self.active.values())
        matches={}
        if tracks and dets:
            # Dummy columns allow unmatched tracks even when detection counts match.
            cost=np.full((len(tracks),len(dets)+len(tracks)),1.01)
            for i,t in enumerate(tracks):
                dt=self.frame-t['frame']
                x,y,_,h=t['box']
                vx,vy=t['velocity']
                for j,d in enumerate(dets):
                    if t['color']!=d['color']: continue
                    a,b,_,z=d['box']
                    gap=hypot(x+vx*dt-a,y+vy*dt-b)
                    c=gap/(radius*dt**.5)+.15*abs(h-z)/max(h,z)
                    if c<=1: cost[i,j]=c
                    else: cost[i,j]=2
            # Mark all invalid real pairs so dummy assignments always win.
            real=cost[:,:len(dets)]
            real[real>1]=2
            ii,jj=linear_sum_assignment(cost)
            matches={int(j):tracks[i] for i,j in zip(ii,jj) if j<len(dets) and cost[i,j]<=1}
        for j,d in enumerate(dets):
            t=matches.get(j)
            x,y=d['box'][:2]
            if t is None:
                self.uid+=1
                d.update(id=self.uid,delta=None,velocity=[0.,0.],age=1,gap=0)
            else:
                dt=self.frame-t['frame']
                delta=[x-t['box'][0],y-t['box'][1]]
                alpha=.7 if t['age']>=2 else 1.
                velocity=[alpha*p/dt+(1-alpha)*v for p,v in zip(delta,t['velocity'])]
                d.update(id=t['id'],delta=delta,velocity=velocity,age=t['age']+1,gap=dt-1)
            d['forecast']=[[round(x+k*d['velocity'][0],2),round(y+k*d['velocity'][1],2)] for k in (1,2,3)]
            self.active[d['id']]=dict(d,frame=self.frame)
        self.active={i:t for i,t in self.active.items() if self.frame-t['frame']<=self.max_gap}
        return dets

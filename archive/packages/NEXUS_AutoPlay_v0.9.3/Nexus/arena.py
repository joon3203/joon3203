"""One lane. Integer distances, simultaneous damage, one tick per decision."""
import random
import numpy as np

ACTIONS = ('advance','back','farm','trade','cast','evade','hold')
COLORS = ((64,221,255),(255,104,108))
BASE = (8,92)
DIR = (1,-1)
MAXHP = (100,100,32,32)

FIELD=np.full((192,512,3),(12,25,36),dtype=np.uint8)
FIELD[:,64:449]=(23,47,54)

class World:
    def __init__(self, seed=0):
        self.t = 0
        self.x = [12,8,11,8,88,92,89,92]
        self.hp = list(MAXHP)*2
        self.cd = [0,0]
        self.incoming = [0,0]
        self.cs = [0,0]
        self.kills = [0,0]
        self.dodges = [0,0]
        self.rng = random.Random(seed)
        self.wave()

    def wave(self):
        for j in (2,3):
            life = self.rng.randint(23,32) if self.rng else 28
            for k in (j,j+4):
                if self.t==0 or self.hp[k]==0:
                    self.hp[k]=life
                    self.x[k]=BASE[k//4]+DIR[k//4]*(3-j)*4

    def copy(self):
        w = World.__new__(World)
        w.t, w.rng = self.t, None
        for key in ('x','hp','cd','incoming','cs','kills','dodges'):
            setattr(w,key,getattr(self,key).copy())
        return w

    def targets(self,s,pos,radius):
        e=4*(1-s)
        return [j for j in (e+2,e+3) if self.hp[j] and abs(pos-self.x[j])<=radius]

    def step(self,actions):
        damage=[0]*8
        last=[None,None]
        old=self.x.copy()
        for s,a in enumerate(actions):
            i=4*s
            if a in (0,1):
                self.x[i]=max(4,min(96,old[i]+DIR[s]*(4 if a==0 else -5)))
            if self.incoming[s]:
                if a==5: self.dodges[s]+=1
                else: damage[i]+=22
        self.incoming=[0,0]
        for s,a in enumerate(actions):
            i,e=4*s,4*(1-s)
            p=self.x[i]
            gap=abs(p-self.x[e])
            if a==4 and not self.cd[s] and gap<=27:
                self.incoming[1-s]=1
                self.cd[s]=6
            elif a==3 and gap<=16:
                damage[e]+=10
            elif a==2:
                near=[k for k in (e+2,e+3) if self.hp[k] and abs(old[k]-p)<=15]
                if near:
                    j=min(near,key=lambda j:self.hp[j])
                    last[s]=j
                    damage[j]+=11
                elif abs(p-BASE[1-s])<=14:
                    damage[e+1]+=8
            self.cd[s]=max(0,self.cd[s]-1)
            for j in (i+2,i+3):
                if not self.hp[j]: continue
                q=old[j]
                foes=[k for k in (e+2,e+3) if self.hp[k] and abs(old[k]-q)<=8]
                if abs(q-BASE[1-s])<=18: damage[e+1]+=4
                elif foes: damage[min(foes,key=lambda k:self.hp[k])]+=4
                elif abs(q-self.x[e])<=8: damage[e]+=3
                else: self.x[j]=q+DIR[s]*3
        for s in (0,1):
            e=4*(1-s)
            near=[j for j in (e+2,e+3,e) if self.hp[j] and abs(BASE[s]-self.x[j])<=18]
            if near: damage[near[0]]+=15 if near[0]==e else 6
        for j,d in enumerate(damage):
            self.hp[j]=max(0,self.hp[j]-d)
        for s,j in enumerate(last):
            i=4*s
            if j is not None and self.hp[j]==0: self.cs[s]+=1
            if self.hp[i]==0:
                self.kills[1-s]+=1
                self.hp[i]=100
                self.x[i]=BASE[s]
                self.incoming[s]=0
            elif abs(self.x[i]-BASE[s])<=6:
                self.hp[i]=min(100,self.hp[i]+9)
        self.t+=1
        if self.t%22==0: self.wave()

    def score(self,s):
        return self.hp[4*s+1]+15*self.kills[s]+4*self.cs[s]

    def frame(self):
        # RGB viewport. Each unit occupies a dedicated depth band.
        f=FIELD.copy()
        for j,(p,h) in enumerate(zip(self.x,self.hp)):
            if not h: continue
            s=j//4
            x,y=56+4*p,4+j*21
            c=COLORS[s]
            f[y:y+3,x-50:x-50+MAXHP[j%4]]=(56,65,76)
            f[y:y+3,x-50:x-50+h]=c
            r=(6,7,3,3)[j%4]
            f[y+10-r:y+11+r,x-r:x+r+1]=c
            if j%4==0:
                f[y+18,x:x+self.cd[s]]=(255,208,64)
                if self.incoming[s]: f[y+5:y+16,x+10:x+13]=(255,208,64)
        # Wave clock and scoreboard
        f[174,4:4+self.t%22]=255
        for s in range(2):
            for k,stat in enumerate((self.cs,self.kills,self.dodges)):
                f[177+s*7+k*2,4:4+stat[s]]=COLORS[s]
        return f

def observe(rgb):
    if rgb.shape!=(192,512,3): raise ValueError('Expected Nexus RGB viewport')
    w=World.__new__(World)
    w.rng=None
    w.x,w.hp,w.cd,w.incoming=[],[],[],[]
    channel=rgb[:,:,0]
    for j in range(8):
        y=4+j*21
        mask=channel[y+10]==COLORS[j//4][0]
        if not mask.any() and j%4<2: raise ValueError('Missing hero or tower')
        center=int(mask.argmax())+(6,7,3,3)[j%4]
        w.x.append((center-56)//4 if mask.any() else BASE[j//4])
        w.hp.append(int(np.count_nonzero(channel[y]==COLORS[j//4][0])))
        if j%4==0:
            w.cd.append(int(np.count_nonzero(channel[y+18]==255)))
            w.incoming.append(int(channel[y+10,center+10]==255))
    w.t=int(np.count_nonzero(channel[174]==255))
    w.cs,w.kills,w.dodges=([int(np.count_nonzero(channel[177+s*7+k*2]==COLORS[s][0])) for s in range(2)] for k in range(3))
    return w

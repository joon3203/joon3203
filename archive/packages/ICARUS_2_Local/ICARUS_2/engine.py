import csv, math, datetime, os
from pathlib import Path
import numpy as np

WINDOW=20
WARM=200
RATE=.018
THRESH=.55
COST=.20
SAMPLE=Path(__file__).with_name('GOOG.csv')

def load(path):
    days=[]; bars=[]
    with open(path,encoding='utf-8-sig') as f:
        for row in csv.DictReader(f):
            r={k.strip().lower():v for k,v in row.items()}
            d=datetime.datetime.fromisoformat(r['date'])
            if days and d<=days[-1]: raise ValueError('시간 중복 또는 역순')
            days.append(d)
            o,h,l,c,v=[float(r[k]) for k in ('open','high','low','close','volume')]
            if not all(map(math.isfinite,(o,h,l,c,v))) or not (0<l<=min(o,c)<=max(o,c)<=h and v>=0):
                raise ValueError(f'OHLCV 확인 {d}')
            bars.append((o,h,l,c,v))
    if len(days)<WINDOW+WARM+2: raise ValueError('최소 222개 봉 필요')
    return [d.isoformat(' ') for d in days],np.array(bars)

def features(a):
    o,h,l,c,v=a[1:].T
    p=a[:-1,3]
    z=np.column_stack((np.log(c/p)*40,np.log(o/p)*40,np.log(h/l)*25,
                       np.log(c/o)*40,np.log((1+v)/(1+a[:-1,4]))))
    return np.clip(z,-4,4).astype('float32')

def init():
    rng=np.random.default_rng(18)
    return [rng.normal(0,.12,(15,12)).astype('float32'),np.zeros(12,'f'),
            rng.normal(0,.08,(24,2)).astype('float32'),np.zeros(2,'f')]

class Model:
    def __init__(self,backend='numpy'):
        self.params=init()
        self.backend=backend
        if backend!='numpy':
            import torch
            self.t=torch
            device='mps' if backend=='auto' and torch.backends.mps.is_available() else 'cpu'
            self.backend='torch-'+device
            self.params=[torch.tensor(a,device=device,requires_grad=True) for a in self.params]
    def predict(self,x):
        # shared causal 3-bar convolution, pooled and last hidden states
        a=np.concatenate([x[:-2],x[1:-1],x[2:]],axis=1)
        w,b,u,d=self.params
        if self.backend=='numpy':
            h=np.tanh(a@w+b)
            r=np.r_[h.mean(0),h[-1]]
            p=1/(1+np.exp(-np.clip(r@u+d,-40,40)))
            self.cache=a,h,r,p.copy()
            return p.astype(float)
        t=self.t
        h=t.tanh(t.as_tensor(a,device=w.device)@w+b)
        self.logits=t.cat([h.mean(0),h[-1]])@u+d
        return self.logits.detach().sigmoid().cpu().numpy().astype(float)
    def learn(self,y):
        if self.backend=='numpy':
            a,h,r,p=self.cache
            dz=(p-y)/2
            dr=self.params[2]@dz
            dh=np.tile(dr[:12]/len(h),(len(h),1))
            dh[-1]+=dr[12:]
            da=dh*(1-h*h)
            for param,g in zip(self.params,[a.T@da,da.sum(0),np.outer(r,dz),dz]):
                param-=RATE*g
        else:
            t=self.t
            t.nn.functional.binary_cross_entropy_with_logits(self.logits,t.as_tensor(y,device=self.logits.device)).backward()
            with t.no_grad():
                for p in self.params:
                    p-=RATE*p.grad
                    p.grad=None
    def weights(self):
        return [x if self.backend=='numpy' else x.detach().cpu().numpy() for x in self.params]

class Replay:
    def __init__(self,path=SAMPLE,backend='numpy'):
        self.days,self.a=load(path)
        self.x=features(self.a)
        self.m=Model(backend)
        self.i=WINDOW
        self.rows=[]
        self.prob=None
        for _ in range(WARM):
            self.preview()
            self.step(None,False)
    def preview(self):
        if self.prob is None: self.prob=self.m.predict(self.x[self.i-WINDOW:self.i])
        return self.prob.copy()
    def step(self,choice=None,record=True):
        if self.i>=len(self.a)-1: raise StopIteration
        if choice not in (None,'up','down','pass'): raise ValueError()
        pc,po=map(float,self.preview())
        i=self.i
        o,_,_,c,_=self.a[i+1]
        y=np.array([c>self.a[i,3],c>o],dtype='float32')
        net=float((c/o-1)*100-COST)
        row=dict(date=self.days[i+1],pc=pc,po=po,yc=int(y[0]),yo=int(y[1]),
                 net=net,trade=po>=THRESH,choice=choice,prev=bool(self.a[i,3]>self.a[i-1,3]))
        if record:self.rows.append(row)
        self.m.learn(y)
        self.i+=1
        self.prob=None
        return row
    def save(self,folder):
        folder=Path(folder);folder.mkdir(parents=True,exist_ok=True)
        if self.rows:
            with open(folder/'decisions.csv','w',newline='') as f:
                w=csv.DictWriter(f,fieldnames=self.rows[0]);w.writeheader();w.writerows(self.rows)
        self.preview()
        np.savez(folder/'weights.npz',*self.m.weights(),asof=self.days[self.i],next_prob=self.prob)

def score(rows):
    n=len(rows)
    def calc(values):
        a=list(values)
        return round(100*sum(a)/len(a),2) if a else None
    def trade(part):
        vals=[r['net'] for r in part]
        return dict(count=len(vals),win=calc(x>0 for x in vals),
                    mean=round(sum(vals)/len(vals),4) if vals else None)
    chosen=[r for r in rows if r['choice'] in ('up','down')]
    return dict(n=n,close=calc((r['pc']>=.5)==r['yc'] for r in rows),
        always_up=calc(r['yc'] for r in rows),
        repeat=calc(r['prev']==r['yc'] for r in rows),
        intraday_up=calc(r['yo'] for r in rows),
        ai_up=trade(r for r in rows if r['po']>=.5),
        intraday=calc((r['po']>=.5)==r['yo'] for r in rows),
        brier=round(sum((r['po']-r['yo'])**2 for r in rows)/n,5) if n else None,
        paired=len(chosen),human=calc((r['choice']=='up')==r['yo'] for r in chosen),
        paired_ai=calc((r['po']>=.5)==r['yo'] for r in chosen),
        human_trades=trade(r for r in rows if r['choice']=='up'),
        ai_trades=trade(r for r in rows if r['trade']),
        every=trade(rows))

from engine import Model,np
from collections import deque

class Online:
    """Per-symbol observations. All due forecasts scored before next issuance."""
    def __init__(self):
        self.states={}
        self.last=None
        self.updates=0
        self.loss=0.
    def observe(self,now,quotes):
        sec=int(now)
        valid={q['symbol']:q for q in quotes if q['price']}
        if self.last is not None and sec-self.last not in (0,1): self.states.clear()
        for s in set(self.states)-set(valid): del self.states[s]
        if sec!=self.last:
            self.last=sec
            for s,q in valid.items():
                if s not in self.states:
                    self.states[s]=dict(net=Model(),x=deque(maxlen=20),pending=deque(),p=None,n=0)
                st=self.states[s]
                mid=(q['ask']+q['bid'])/2
                prev=st.get('prev',mid)
                st['prev']=mid
                st['x'].append([np.clip(1000*(mid/prev-1),-4,4),q['imb'],
                    min(4,q['spread']*4),np.clip(1000*(q['price']/mid-1),-4,4),1.])
                if len(st['x'])<20: continue
                net=st['net']
                while st['pending'] and st['pending'][0][0]<=sec:
                    due,x,old,ask,forecast=st['pending'].popleft()
                    if due!=sec:continue
                    y=np.array([mid>old,100*(q['bid']/ask-1)>.2],dtype='float32')
                    self.loss+=(forecast-float(y[0]))**2
                    net.predict(x)
                    net.learn(y)
                    self.updates+=1
                    st['n']+=1
                x=np.array(st['x'],dtype='float32')
                st['p']=float(net.predict(x)[0])
                st['pending'].append((sec+10,x,mid,q['ask'],st['p']))
        for q in quotes:
            st=self.states.get(q['symbol'],{})
            q.update(score=st.get('p'),samples=st.get('n',0))
    def info(self):
        return dict(updates=self.updates,brier=self.loss/self.updates if self.updates else None)

def decision(now,pos,rows,quotes):
    if pos:
        return dict(kind='모의 매수' if now-pos['start']<3 else '모의 보유',
                    symbol=pos['symbol'],price=pos['entry'],at=pos['start'],note='가상 1주 · 진입가')
    if rows and now-rows[-1]['end']<5:
        r=rows[-1]
        return dict(kind='모의 매도' if r['exit'] else '관찰 중단',symbol=r['symbol'],
            price=r['exit'],at=r['end'],note=r['reason'])
    return dict(kind='관망',symbol='',price=None,at=now,
            note='시세 확인 중' if not quotes else '학습 중 또는 진입 조건 미충족')

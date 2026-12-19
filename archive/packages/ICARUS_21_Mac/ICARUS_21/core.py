from broker import number,datetime,time,threading,math
from collections import deque
class Feed:
    def __init__(self,symbol,demo=False):
        self.symbol=symbol
        self.topics=['trade:us','orderbook:us']
        self.lock=threading.Lock()
        self.data=dict(symbol=symbol,demo=demo,epoch=0)
        self.reset('연결 준비')
    def reset(self,status):
        with self.lock:
            self.data.update(status=status,book=None,tick=None,epoch=self.data['epoch']+1)
    def snapshot(self):
        with self.lock: return dict(self.data)
    def frame(self,m):
        kind=m.get('type')
        if kind=='subscriptions':
            if not all(t+':'+self.symbol in m.get('subscribed',[]) for t in self.topics):
                raise PermissionError()
            self.reset('구독 확인 · 갱신 대기')
        elif kind=='error':
            if m.get('error',{}).get('code')=='server-shutdown': raise ConnectionError()
            raise PermissionError()
        elif kind=='message':
            topic=m.get('topic')
            if topic not in [t+':'+self.symbol for t in self.topics]: return
            k='book' if topic.startswith('orderbook:') else 'tick'
            v=None
            try:
                d=m['data']
                if d.get('currency','USD')!='USD': raise ValueError()
                stamp=datetime.fromisoformat(d['timestamp'].replace('Z','+00:00'))
                if stamp.tzinfo is None: raise ValueError()
                ts=stamp.timestamp()
                if k=='book':
                    b,a=d['bids'][0],d['asks'][0]
                    bid,ask=number(b['price']),number(a['price'])
                    if ask<bid: raise ValueError()
                    v=dict(ts=ts,bid=bid,ask=ask,bv=number(b['volume']),av=number(a['volume']))
                else: v=dict(ts=ts,price=number(d['price']),volume=number(d['volume']))
            except (LookupError,TypeError,ValueError,AttributeError): pass
            with self.lock:
                old=self.data[k]
                if v and old and v['ts']<old['ts']: return
                self.data.update(status='수신 중',**{k:v})

def quote(data,now):
    b,q=data['book'],data['tick']
    if not b or not -0.5<=now-b['ts']<3 or min(b['av'],b['bv'])<1: return None
    return dict(symbol=data['symbol'],bid=b['bid'],ask=b['ask'],ts=b['ts'],
        spread=100*(1-b['bid']/b['ask']),imb=(b['bv']-b['av'])/(b['bv']+b['av']),
        price=q['price'] if q and -0.5<=now-q['ts']<3 else None)

class Paper:
    def __init__(self,cost=.2):
        self.hist={}
        self.pos=None
        self.rows=[]
        self.cool={}
        self.cost=cost
        self.last=0
    def step(self,now,quotes,ai=None,online=False):
        gap=now-self.last
        if gap>2 or gap<0: self.hist.clear()
        self.last=now
        symbol_map={q['symbol']:q for q in quotes}
        for s in list(self.hist):
            if s not in symbol_map: del self.hist[s]
        for s,q in symbol_map.items():
            h=self.hist.setdefault(s,deque())
            while h and h[0][0]<now-11: h.popleft()
            mid=(q['bid']+q['ask'])/2
            q['move']=100*(mid/h[0][1]-1) if h and now-h[0][0]>=10 else None
            h.append((now,mid))
        if self.pos:
            p=self.pos
            s=p['symbol']
            q=symbol_map.get(s)
            dt=now-p['start']
            if not q or gap>2 or gap<0 or dt>62: return self.close(now,None,'데이터 공백')
            net=100*(q['bid']/p['entry']-1)-self.cost
            if dt>=60 or net<=-0.75 or net>=1.5: return self.close(now,q['bid'],'시간' if dt>=60 else '손익 경계')
            return
        for q in sorted(quotes,key=lambda x:x['move'] or 0,reverse=True):
            s=q['symbol']
            if q['move'] is None or q['move']<.35 or q['spread']>.25 or q['imb']<.15 or not q['price']: continue
            if not 2<=q['ask']<=50 or self.cool.get(s,0)>now: continue
            if online and (q.get('samples',0)<10 or q['score']<.5): continue
            if ai is not None:
                a=ai.get(s,{})
                if a.get('verdict')!='CLEAR' or not 0<=now-a['at']<600: continue
            self.pos=dict(symbol=s,start=now,entry=q['ask'],cost=self.cost,move=q['move'],
                online=online,score=q.get('score'),samples=q.get('samples'),ai=ai is not None,ai_at=ai[s]['at'] if ai is not None else None)
            break
    def close(self,t,price,reason):
        p=self.pos
        p.update(end=t,exit=price,reason=reason,net=None if price is None else 100*(price/p['entry']-1)-self.cost)
        self.rows.append(p)
        self.cool[p['symbol']]=t+60
        self.pos=None
        return p

def stats(rows):
    vals=[p['net'] for p in rows if p['net'] is not None]
    n=len(vals)
    return dict(n=n,missing=len(rows)-n,wins=sum(x>0 for x in vals),
        pct=round(100*sum(x>0 for x in vals)/n,2) if n else None,
        mean=round(sum(vals)/n,4) if n else None,
        usd=round(sum(p['entry']*p['net']/100 for p in rows if p['net'] is not None),4))

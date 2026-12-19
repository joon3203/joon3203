from live import Online,decision
from core import Paper,stats
import unittest,math,json

def simulate(seconds=720,seed=None):
    import random
    rng=random.Random(seed)
    prices=[10.,15.,20.]
    m=Online()
    p,c=Paper(),Paper()
    events=set()
    for i in range(seconds*4):
        t=i/4
        quotes=[]
        for j,s in enumerate(('DEMO','SAMPLE','TEST')):
            price=round((10+j*5)*(1+.018*math.sin(t/13+j)),3)
            if seed is not None:
                prices[j]*=math.exp(rng.gauss(-.0000005,.001))
                price=round(prices[j],3)
            quotes.append(dict(symbol=s,bid=price,ask=price+.01,price=price,imb=80/280,spread=1/(price+.01)))
        m.observe(t,quotes)
        c.step(t,[dict(q) for q in quotes])
        p.step(t,quotes,online=True)
        events.add(decision(t,p.pos,p.rows,quotes)['kind'])
    return dict(seed=seed,seconds=seconds,events=sorted(events),online=stats(p.rows),control=stats(c.rows),learn=m.info())

class Live(unittest.TestCase):
    def test_label_delay(self):
        m=Online()
        q=dict(symbol='ABC',ask=10.01,bid=10.,price=10.,spread=.1,imb=.3)
        for t in range(29):m.observe(t,[q])
        self.assertEqual(m.updates,0)
        m.observe(29,[q]);m.observe(29.25,[q])
        self.assertEqual(m.updates,1)
        m.observe(30,[])
        m.observe(31,[q])
        self.assertIsNone(q['score'])
    def test_sessions(self):
        r=simulate(180)
        self.assertTrue({'관망','모의 매수','모의 매도','모의 보유'}<=set(r['events']))
        self.assertGreater(r['online']['n'],0)
    def test_disconnect(self):
        m=Online()
        q=dict(symbol='X',ask=10.01,bid=10.,price=10.,spread=.1,imb=.3)
        for t in range(40):m.observe(t,[q])
        m.observe(55,[q])
        self.assertEqual(q['samples'],0)
        self.assertIsNone(q['score'])
if __name__=='__main__':print(json.dumps([simulate(),simulate(3600,18)],ensure_ascii=False,indent=2))

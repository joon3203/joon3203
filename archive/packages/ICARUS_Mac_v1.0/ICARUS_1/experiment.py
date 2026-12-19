"""Offline synthetic test. Fixed scenarios, no AI or historical quotes."""
from core import Paper,stats
from random import Random
import json,math

def run(seed,drift,cost):
    rng=Random(seed)
    lab=Paper(cost)
    for i in range(1000):
        price=10.
        lab.hist.clear()
        for j in range(72):
            price*=1.0005 if j<=10 else math.exp(drift+rng.gauss(0,.0017))
            q=dict(symbol='SIM',bid=price*.9995,ask=price*1.0005,price=price,
                   spread=.1,imb=.3)
            lab.step(10000+i*200+j,[q])
            if not lab.pos and j>=10: break
    assert len(lab.rows)==1000
    return stats(lab.rows)
if __name__=='__main__':
    print(json.dumps({f'{d} / {c}':run(20261218,d,c) for d,c in [(0,.2),(.00015,.2),(-.00015,.2),(0,.4)]},indent=2))

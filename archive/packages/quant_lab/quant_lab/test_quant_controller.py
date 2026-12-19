import datetime as dt
import math
import unittest
import quant_controller as q


def bars(n=70):
    start=dt.datetime(2026,10,20,tzinfo=dt.timezone.utc)
    return [dict(time=start+dt.timedelta(minutes=i),open=100.,high=100.5,
                 low=99.5,close=100.,volume=100000.) for i in range(n)]

class TestQuantLab(unittest.TestCase):
    def test_size_within_budget(self):
        qty,cost=q.position_size(30000.,30000.,100.)
        self.assertGreaterEqual(cost,5000.)
        self.assertLessEqual(cost,30000.*q.MAX_EXPOSURE+1e-6)
        self.assertAlmostEqual(cost,30000*q.RISK_FRACTION/q.STOP_PCT)

    def test_next_open_not_signal_close(self):
        cs=bars()
        flags=[False]*len(cs);flags[35]=True
        cs[36].update(open=110.,high=110.2,low=109.7,close=110.)
        original=q.signals
        q.signals=lambda candles:(flags,None,None,None)
        try: result=q.backtest(cs)
        finally: q.signals=original
        self.assertEqual(len(result['trades']),1)
        self.assertAlmostEqual(result['trades'][0]['buy_price'],110*(1+q.SLIP),places=5)

    def test_same_bar_collision_stop_first(self):
        cs=bars()
        flags=[False]*len(cs);flags[35]=True
        cs[36].update(open=100.,high=110.,low=90.,close=100.)
        original=q.signals
        q.signals=lambda candles:(flags,None,None,None)
        try: result=q.backtest(cs)
        finally: q.signals=original
        self.assertEqual(result['trades'][0]['reason'],'STOP')
        self.assertLess(result['trades'][0]['pnl'],0)

    def test_no_last_bar_entry(self):
        cs=bars()
        flags=[False]*len(cs);flags[-2]=True
        original=q.signals
        q.signals=lambda candles:(flags,None,None,None)
        try: result=q.backtest(cs)
        finally: q.signals=original
        self.assertEqual(len(result['trades']),0)

    def test_synthetic_is_repeatable(self):
        a=q.synthetic_candles(100)
        b=q.synthetic_candles(100)
        self.assertEqual(a,b)

    def test_rsi_bounds(self):
        v=q.rsi([100+math.sin(i/4) for i in range(80)])
        self.assertTrue(all(0<=x<=100 for x in v if x is not None))

if __name__ == '__main__': unittest.main()

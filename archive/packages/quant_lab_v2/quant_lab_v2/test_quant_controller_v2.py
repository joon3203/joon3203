import datetime as dt
import unittest
from unittest.mock import patch
import quant_controller_v2 as q


def candles(size=125):
    start=dt.datetime(2026,10,20,tzinfo=dt.timezone.utc)
    return [dict(time=start+dt.timedelta(minutes=i),open=100.,high=100.5,
                 low=99.5,close=100.,volume=100000.) for i in range(size)]


class TestQuantLabV2(unittest.TestCase):
    def test_strategy_validations(self):
        with self.assertRaises(ValueError): q.signals(candles(),'invalid')
        self.assertEqual(len(q.signal_conditions(candles())),125)
    def test_active_produces_more_signals_than_breakout_on_synthetic(self):
        bars=q.synthetic_candles(1300)
        n_active=sum(q.signals(bars,'active')[0])
        n_break=sum(q.signals(bars,'breakout')[0])
        self.assertGreater(n_active,n_break)
    def test_trade_next_bar_open(self):
        bars=candles()
        bars[36].update(open=105.,low=104.9,high=105.2,close=105.)
        f=[False]*len(bars);f[35]=True
        with patch.object(q,'signals',return_value=(f,None,None,None)):
            r=q.backtest(bars)
        self.assertTrue(r['trades'])
        self.assertAlmostEqual(r['trades'][0]['buy_price'],105*(1+q.SLIP),places=6)
    def test_collision_favors_loss(self):
        bars=candles()
        bars[36].update(low=90.,high=110.)
        f=[False]*len(bars);f[35]=True
        with patch.object(q,'signals',return_value=(f,None,None,None)):
            r=q.backtest(bars)
        self.assertEqual(r['trades'][0]['reason'],'STOP')
    def test_no_buy_on_last_bar(self):
        bars=candles()
        f=[False]*len(bars);f[-2]=True
        with patch.object(q,'signals',return_value=(f,None,None,None)):
            r=q.backtest(bars)
        self.assertEqual(r['trades'],[])
    def test_fee_and_slip_make_flat_exit_unprofitable(self):
        bars=candles()
        bars[36].update(high=100.,low=100.,close=100.)
        f=[False]*len(bars);f[35]=True
        with patch.object(q,'signals',return_value=(f,None,None,None)):
            r=q.backtest(bars)
        self.assertLess(r['trades'][0]['pnl'],0)
    def test_signal_never_looks_forward(self):
        bars=q.synthetic_candles(100)
        prior=q.signal_conditions(bars[:90])[-1]
        bars[90]['close'] *= 10
        after=q.signal_conditions(bars[:91])[-2]
        self.assertEqual(prior['ok'],after['ok'])
        self.assertEqual(prior['checks'],after['checks'])
    def test_synthetic_results_are_reproducible(self):
        a=q.backtest(q.synthetic_candles(350))
        b=q.backtest(q.synthetic_candles(350))
        self.assertEqual(a['final'],b['final'])
    def test_warmup(self):
        s=q.signal_conditions(candles(35))
        self.assertFalse(s[0]['ok'])
    def test_position_size(self):
        qty,cost=q.position_size(30000.,30000.,100.)
        self.assertGreaterEqual(cost,5000.)
        self.assertLessEqual(cost,30000.*q.MAX_EXPOSURE + 1e-6)

if __name__=='__main__': unittest.main()

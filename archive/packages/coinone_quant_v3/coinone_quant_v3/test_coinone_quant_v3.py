import datetime as dt
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import coinone_quant_v3 as q


class QuantTests(unittest.TestCase):
    def setUp(self):
        self.cfg={'fee':0.0025,'slip':0.0005,'stop':0.012,'take':0.024,
                  'risk':0.01,'exposure':0.65,'hold':25,'cooldown':3}

    def test_rsi_constant(self):
        self.assertEqual(q.rsi([100.0]*40)[-1],100)

    def test_fee_cost_is_included(self):
        self.assertAlmostEqual(q.entry_budget(30000,30000,0.012),19500)
        bars=q.synthetic(240)
        a=q.backtest(bars,cfg=self.cfg)
        cfg=dict(self.cfg,fee=0,slip=0)
        b=q.backtest(bars,cfg=cfg)
        self.assertLessEqual(a['final'],b['final'])

    def test_no_position_no_profit(self):
        bars=q.synthetic(60)
        with patch.object(q,'signals',return_value=[{'buy':False}]*len(bars)):
            r=q.backtest(bars,cfg=self.cfg)
        self.assertEqual(r['final'],30000)
        self.assertEqual(r['count'],0)

    def test_next_open_not_signal_close(self):
        bars=q.synthetic(44)
        marks=[{'buy':False}]*len(bars)
        marks[34]={'buy':True}
        with patch.object(q,'signals',return_value=marks):
            res=q.backtest(bars,cfg=self.cfg)
        self.assertEqual(res['count'],1)
        entry=q.iso(bars[35]['time'])
        self.assertEqual(res['trades'][0]['entry'],entry)
        self.assertAlmostEqual(res['trades'][0]['buy'],round(bars[35]['open']*1.0005,7))

    def test_stop_wins_same_bar(self):
        bars=q.synthetic(43)
        marks=[{'buy':False}]*len(bars)
        marks[34]={'buy':True}
        bars[35]['low']=bars[35]['open']*0.9
        bars[35]['high']=bars[35]['open']*1.1
        with patch.object(q,'signals',return_value=marks):
            res=q.backtest(bars,cfg=self.cfg)
        self.assertEqual(res['trades'][0]['reason'],'STOP')

    def test_no_paper_orders_endpoints(self):
        self.assertEqual(q.BASE,'https://api.coinone.co.kr')
        self.assertNotIn('/v2.1/order',Path(q.__file__).read_text())

    def test_parser_params(self):
        a=q.parser_args(['demo','--fee-bps','4','--symbol','SOL'])
        self.assertEqual(q.settings(a)['fee'],0.0004)

    def test_candle_parse(self):
        d={'timestamp':1760000000000,'open':'100','high':'105','low':'98',
           'close':'102','quote_volume':'9000000'}
        self.assertEqual(q.parse_chart_item(d)['close'],102)

    def test_pagination_dedupe_exclude_current(self):
        now=dt.datetime.now(dt.timezone.utc)
        minute=int(now.timestamp()//60)*60
        # 120 complete historical candles + 1 in-progress
        times=[(minute-i*60)*1000 for i in range(0,121)]
        def mk(ts):
            return {'timestamp':ts,'open':'100','high':'101','low':'99','close':'100','quote_volume':'1'}
        calls=[]
        def fake_request(path,params):
            calls.append(params.copy())
            stop=params.get('timestamp',float('inf'))
            candidates=[mk(t) for t in times if t<=stop]
            return {'chart':candidates[:params['size']]}
        with patch.object(q,'request_json',side_effect=fake_request):
            bars=q.fetch_candles('SOL',100)
        self.assertEqual(len(bars),100)
        self.assertLess(bars[0]['time'],bars[-1]['time'])
        self.assertGreaterEqual(len(calls),1)
        self.assertLess(bars[-1]['time'],dt.datetime.now(dt.timezone.utc))

    def test_state_save_json(self):
        with tempfile.TemporaryDirectory() as folder:
            f=Path(folder)/'x.json'
            q.save_state(f,{'cash':30000,'time':dt.datetime.now(dt.timezone.utc).isoformat()})
            self.assertIn('30000',f.read_text())

if __name__=='__main__':
    unittest.main()

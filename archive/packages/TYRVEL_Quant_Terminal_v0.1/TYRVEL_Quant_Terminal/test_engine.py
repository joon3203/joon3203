import unittest
import pandas as pd
import numpy as np
from engine import features, outcome_labels, analyze_model, book_stats, journal_stats, equity_stats
class Test(unittest.TestCase):
    def test_book(self):
        r=book_stats({'asks':[{'price':'10.2','volume':'100'},{'price':'10.1','volume':'100'}],'bids':[{'price':'10','volume':'300'},{'price':'9.9','volume':'100'}]})
        self.assertAlmostEqual(r['imbalance'],1/3); self.assertAlmostEqual(r['ask'],10.1)
    def test_barrier(self):
        d=pd.DataFrame({'open':[100,100,100], 'high':[100,103,103],'low':[100,98,99],'close':[100,102,102],'segment':[1,1,1]})
        z=outcome_labels(d,1,.02,.01,.002); self.assertEqual(z.y.iloc[0],0); self.assertAlmostEqual(z.net_return.iloc[0],-.012)
    def test_journal(self):
        r=journal_stats(pd.DataFrame({'exit_time':['2025-01-01','2025-01-02'],'net_pnl':[20,-10]})); self.assertEqual(r['profit_factor'],2); self.assertEqual(r['win_rate'],.5)
        e=equity_stats(pd.DataFrame({'date':['2025-01-01','2025-01-02','2025-01-03'],'equity':[100,120,90]})); self.assertAlmostEqual(e['mdd'],.25)
    def test_pipeline(self):
        rng=np.random.default_rng(42); rows=[]
        for day in pd.bdate_range('2025-08-01',periods=26):
            stamps=pd.date_range(str(day.date())+' 09:30',periods=390,freq='min',tz='America/New_York'); p=100*np.exp(np.cumsum(rng.normal(0,.003,390)))
            for i,t in enumerate(stamps):
                o=p[max(0,i-1)]; c=p[i]; rows.append((t,o,max(o,c)*1.0005,min(o,c)*.9995,c,100+rng.integers(0,500)))
        raw=pd.DataFrame(rows,columns=['timestamp','open','high','low','close','volume']); d=features(raw)
        self.assertEqual(len(d),26*390); self.assertTrue(np.isnan(d.rvol.iloc[0])); self.assertTrue(np.isfinite(d.rvol.iloc[-1])); self.assertTrue(np.isnan(d.mom1.iloc[390])); self.assertAlmostEqual(d.vwap.iloc[390],(d.high.iloc[390]+d.low.iloc[390]+d.close.iloc[390])/3)
        r=analyze_model(d,10,.008,.008,.002); self.assertIn('test_brier',r); self.assertGreater(r['test_n'],50)
        # Future data may not change earlier features.
        short=features(raw.iloc[:4500]); np.testing.assert_allclose(short.rvol,d.rvol.iloc[:4500],equal_nan=True)
if __name__=='__main__': unittest.main()

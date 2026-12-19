"""Offline unit tests: run python3 -m unittest -v in this folder."""
import csv
import io
import unittest
from datetime import datetime,timedelta,timezone
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch
import pump_scanner as ps


class PumpScannerTest(unittest.TestCase):
    def setUp(self):
        self.bars=ps.demo_bars()
        self.asof=self.bars[-1].t+ps.MINUTE

    def test_synthetic_pump_signal_before_first_five_percent_close(self):
        signals=ps.dedupe_alerts(ps.detect(self.bars,'FANC',asof=self.asof))
        crossing,_,_=ps.daily_thresholds(self.bars,'2026-10-26',self.asof)
        self.assertTrue(signals)
        self.assertLess(signals[0].t,crossing[5])

    def test_not_permitted_to_detect_from_unfinished_candle(self):
        # only_completed must remove the new candle if it has not closed yet
        mid=self.bars[52].t+timedelta(seconds=30)
        got=ps.detect(self.bars,asof=mid)
        self.assertFalse(any(s.t>mid for s in got))

    def test_sparse_time_cannot_create_fake_five_minute_return(self):
        no_signal=list(self.bars)
        for idx in range(49,53):
            no_signal[idx]=ps.Bar(no_signal[idx].t+timedelta(minutes=30), no_signal[idx].o,
                                  no_signal[idx].h,no_signal[idx].l,no_signal[idx].c,no_signal[idx].vol)
        no_signal.sort(key=lambda b:b.t)
        # Only assert any emitted signals have fully contiguous prior 35-min context
        alerts=ps.detect(no_signal)
        for alert in alerts:
            i=next(i for i,b in enumerate(no_signal) if b.t+ps.MINUTE==alert.t)
            self.assertTrue(ps.contiguous(no_signal[i-35:i+1]))

    def test_uninformative_flat_market_never_alerts(self):
        arr=[ps.Bar(x.t,100,100,100,100,90_000) for x in self.bars]
        self.assertEqual(ps.detect(arr),[])

    def test_illiquid_pump_blocked_by_turnover(self):
        arr=[ps.Bar(x.t,x.o,x.h,x.l,x.c,x.vol/1000) for x in self.bars]
        self.assertEqual(ps.detect(arr,min_5m_krw=1_000_000),[])

    def test_identical_close_volumes_no_more_data_leak(self):
        # Alter all candles AFTER signal; early signal must be unchanged.
        initial=ps.detect(self.bars)
        self.assertTrue(initial)
        cut=initial[0].t
        modified=[(ps.Bar(x.t,x.o,x.h,x.l,x.o,1) if x.t>=cut else x) for x in self.bars]
        a=[x for x in initial if x.t<=cut]
        b=[x for x in ps.detect(modified) if x.t<=cut]
        self.assertEqual(a,b)

    def test_risk_notice_timing_and_exclusion(self):
        self.assertFalse(ps.risky('FANC',datetime(2026,10,15,tzinfo=ps.KST)))
        self.assertTrue(ps.risky('FANC',datetime(2026,10,26,tzinfo=ps.KST)))
        self.assertFalse(ps.risky('SOL',datetime(2026,10,26,tzinfo=ps.KST)))
        self.assertFalse(ps.risky('FNCY',datetime(2026,10,26,tzinfo=ps.KST)))

    def test_next_candle_entry_then_five_minute_close(self):
        signal=ps.detect(self.bars)[0]
        outcomes=ps.hypothetical_outcomes(self.bars,signal)
        self.assertIn('5m',outcomes)
        self.assertGreater(outcomes['5m']['gross_pct'],outcomes['5m']['net_toy_pct'])

    def test_csv_load_synthetic_and_no_duplicate_timestamps(self):
        with TemporaryDirectory() as folder:
            path=Path(folder)/'bars.csv'
            with path.open('w',newline='') as f:
                w=csv.writer(f)
                w.writerow(['timestamp','open','high','low','close','quote_volume'])
                for b in self.bars:
                    w.writerow([int(b.t.timestamp()*1000),b.o,b.h,b.l,b.c,b.vol])
            got=ps.load_csv(path)
            self.assertEqual(got,self.bars)

    def test_error_if_api_pagination_does_not_advance(self):
        base=int(self.bars[-1].t.timestamp()*1000)
        def fake(path, params):
            return {'result':'success','chart':[
                {'timestamp':base,'open':'100','high':'100','low':'100','close':'100','quote_volume':'1'}]}
        with patch.object(ps,'request_json',side_effect=fake),patch.object(ps.time,'sleep'):
            with self.assertRaises(RuntimeError):
                ps.fetch_bars('SOL',self.bars[0].t,self.asof,max_pages=4)

if __name__=='__main__':unittest.main()

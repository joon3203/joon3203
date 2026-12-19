import unittest
from h04_historical import buckets,match,prediction
class HistoricalMatchTests(unittest.TestCase):
    def test_counts_after_excluding_q(self):
        a=buckets(['abc','cba','qua','a'],True)
        b=buckets(['xyz','pqr','1234'],True)
        m=match([a,b],10)
        self.assertEqual(m[3],1)
        self.assertEqual(m[4],0)
    def test_position_signal_predicts_samples(self):
        self.assertGreater(prediction(['abc']*55,['abc']*4),0)
        self.assertLess(prediction(['abc']*55,['bca']*4),0)

import unittest
from h04_stream import events,fit,probabilities,scores

class StreamTests(unittest.TestCase):
    def test_number_of_boundaries(self):
        r=events(['abc','def','ghi'],812)
        self.assertEqual(len(r),8)
        self.assertEqual(sum(y for a,b,y in r),2)
        self.assertEqual(r,events(['abc','def','ghi'],812))

    def test_unseen_pair_backs_off(self):
        g,p,q=probabilities(fit(events(['ab','aa','ba'],811)),'a','z')
        self.assertEqual(p,q)

    def test_perfectly_predictable_end(self):
        w=['abx','cdx','efx']*40
        r=scores(w,w)
        self.assertGreater(r['pair']['f1'],.9)

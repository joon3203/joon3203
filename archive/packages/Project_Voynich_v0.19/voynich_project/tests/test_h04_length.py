import unittest
from string import ascii_lowercase
from h04_length import scores,fit_without_length,p_without
from h04_context_historical import prediction
class Length(unittest.TestCase):
    def test_distribution_sums_and_unseen_context(self):
        ts=fit_without_length(['aaa','acc','abba','abb','cab'])
        for h in ('a','ab','zz'):
            for z in (True,False):
                for col in (0,1):
                    self.assertAlmostEqual(sum(p_without(ts,h,c,z)[col] for c in ascii_lowercase),1)
    def test_old_D_and_equal_characters(self):
        tr=['abcd','abba','aac','bbb','ccba'];te=['abac','bbc','acc']
        s=scores(tr,te)
        self.assertAlmostEqual(s['D'],prediction(tr,te))
        self.assertEqual(s['characters'],7)

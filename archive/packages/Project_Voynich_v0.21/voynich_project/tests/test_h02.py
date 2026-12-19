import unittest
from collections import Counter
from h02 import evaluate

class H02(unittest.TestCase):
    def test_matched_stem_initial_and_train_count(self):
        t=Counter({'oa':1,'qoa':1,'xor':1,'xob':4,'yiq':1,'iq':1,'qzz':1})
        h=Counter({'qoa':17,'xor':1,'xob':1,'yiq':1,'qzz':1})
        x=evaluate(t,h,trials=99)
        self.assertEqual(x['eligible_q'],2)
        self.assertEqual(x['matched_q'],1)
        self.assertEqual(x['matched_controls'],1)
        self.assertEqual(x['delta'],1)
    def test_holdout_does_not_create_train_stem(self):
        self.assertEqual(evaluate(Counter(),Counter(['qoa','xor','oa']),trials=99)['q_hits'],0)
    def test_empty_support(self):
        self.assertEqual(evaluate(Counter(),Counter(['qoa','xyr']),trials=99)['matched_q'],0)
    def test_exact_support_differs(self):
        t=Counter({'qoa':2,'xor':3})
        h=Counter(['qoa','xor'])
        self.assertEqual(evaluate(t,h,trials=99)['matched_q'],1)
        self.assertEqual(evaluate(t,h,exact=True,trials=99)['matched_q'],0)

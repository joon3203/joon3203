import string
import unittest
from h04_context import events, fit, prob, evaluate

class TestContext(unittest.TestCase):
    def test_events_skip_start(self):
        self.assertEqual(list(events('abcd',2)),[('a','b',False),('ab','c',False),('bc','d',True)])

    def test_distributions_normalized_and_unseen_backoff(self):
        data=[('f1','1','train','inner','abac'),('f2','2','train','inner','acac')]
        tables=fit(data,2)
        for n,h,e in [(4,'ba',True),(4,'a',False),(10,'zx',False)]:
            v=[prob(tables,n,h,c,e) for c in string.ascii_lowercase]
            for x in zip(*v): self.assertAlmostEqual(sum(x),1.)
        self.assertEqual(prob(tables,10,'zx','a',False),(1/26,1/26))

    def test_hand_exclusion(self):
        data=[('f1','1','train','inner','abac'),('f2','2','train','inner','acac'),
              ('f4','2','holdout','inner','acac')]
        report=evaluate(data,'2',2)
        self.assertEqual(report['train_words'],1)
        self.assertEqual(report['segments']['unseen_word']['characters'],3)

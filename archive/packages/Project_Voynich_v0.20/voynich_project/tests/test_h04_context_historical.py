import unittest
import h04_historical as history
from h04_context_historical import prediction

class TestMatchedContext(unittest.TestCase):
    def test_identical_sources_identical_scores(self):
        split=(['abcd','abca','abac']*5,['abca','abac']*4)
        r=history.compare({'a':split,'b':split},False,prediction)
        self.assertEqual(r['scores']['a'],r['scores']['b'])
        self.assertEqual(r['test_by_length'][4],8)

    def test_context_predictor_empty_training_backs_off_uniformly(self):
        self.assertEqual(prediction([],['abcd','bacd']),0.)

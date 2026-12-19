import unittest
from h04_attribution import scores
from h04_context_historical import prediction as context_score
from h04_historical import prediction as full_score

class Attribution(unittest.TestCase):
    def test_identical_counts_and_reference_scores(self):
        train=['abb','acd','ace','abc']*5
        test=['abd','ace','acf']
        s=scores(train,test)
        self.assertEqual(s['full_characters'],9)
        self.assertEqual(s['matched_nonfirst_characters'],6)
        self.assertAlmostEqual(s['A'],full_score(train,test))
        self.assertAlmostEqual(s['D'],context_score(train,test))
    def test_smoothing_cost_on_constant_corpus(self):
        s=scores(['aaa']*8,['aaa']*2)
        self.assertLess(s['A'],0)
        self.assertAlmostEqual(s['A'],s['B'])

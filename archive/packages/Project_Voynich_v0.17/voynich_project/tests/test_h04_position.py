import unittest
from h04_position import fit,gain_score,evaluate
class PositionTests(unittest.TestCase):
    def test_trained_shape_improves_code_position_prediction(self):
        rows=[('f1','1','train','inner','abc')]*100
        p,q,_=fit(rows)
        self.assertGreater(gain_score('abc','inner',p,q),0)
        self.assertLess(gain_score('cba','inner',p,q),0)
        self.assertEqual(gain_score('abc','last',p,q),0)

    def test_excludes_evaluation_hand_and_holdout(self):
        rows=[('f1','1','train','inner','abc')]*10
        rows += [('f2','2','train','inner','cba')]*20
        rows += [('f3','2','holdout','inner','abc')]*30
        rows += [('f3','1','holdout','inner','xyz')]*30
        r=evaluate(rows,'2')
        self.assertEqual((r['train_words'],r['test_words'],r['unseen_test_chars']),(10,30,0))

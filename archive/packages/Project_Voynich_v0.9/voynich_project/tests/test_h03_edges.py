import unittest
from h03_edges import prepare,test
from voynich import Line
class H03(unittest.TestCase):
    def test_gaps_and_edge_slots(self):
        x=Line('f1r','1','A','1','H',['aa','ab',None,'zz','zy'])
        self.assertEqual(prepare([x])[0][2:],([0,1,3,4],[1,3],[0,3],set()))
    def test_same_outcome_and_denominators(self):
        x=Line('f1r','1','A','1','H',['aa','ab','ac','xx','xy'])
        r=test([x],19)
        for k,n in [('all_eligible',4),('interior_only',2)]:
            self.assertEqual(r['fixed_edges'][k]['edges'],n)
            self.assertEqual(r['fixed_edges'][k]['observed'],r['unrestricted_same_edges'][k]['observed'])

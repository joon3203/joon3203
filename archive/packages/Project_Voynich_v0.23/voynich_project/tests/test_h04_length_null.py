from collections import Counter
import unittest
from h04_length_null import scramble,rows,total
from h04_length import scores
class Null(unittest.TestCase):
    def test_margins_and_targets(self):
        rs=rows(['abcd','abcde','abcdcd','abda','aaaa','aabaa']*9)
        t=scramble(rs,3013)
        self.assertEqual(Counter((h,e,n) for h,c,e,n in rs),Counter((h,e,n) for h,c,e,n in t))
        self.assertEqual([r[:3] for r in rs],[r[:3] for r in t])
        self.assertNotEqual(rs,t)
    def test_unshuffled_matches(self):
        a=['abcd','abca','abdb','abbc','abdcd'];b=['abaa','cccca']
        x,y=total(rows(a),rows(b))
        s=scores(a,b)
        self.assertAlmostEqual(x,s['D_base'])
        self.assertAlmostEqual(y,s['D_pos'])

from h04_second_split import choose,split
import unittest
class SecondSplit(unittest.TestCase):
    def test_group_disjoint_even_if_hand_differs(self):
        rows=[('f1','1','train','inner','abc'),('f1','2','train','inner','abc'),
              ('f2','2','train','inner','dff'),('f3','1','holdout','inner','eqq'),
              ('f4','2','holdout','inner','abb')]
        self.assertEqual(split(rows,'1',{'f1','f3'}),([('f2','dff')],[('f1','abc')]))
    def test_stable_and_balanced(self):
        s=['f'+str(n) for n in range(11)]
        self.assertEqual(len(choose(s)),3)
        self.assertEqual(choose(s),choose(list(reversed(s))))

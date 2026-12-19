import unittest, random
from collections import Counter
from calibrate_adjacency import make
from h03_structure import get_design
class CalibrationTests(unittest.TestCase):
    def test_preserves_fixed_slots_and_block_margins(self):
        w=['q','aa','ab',None,'yy','xy','az','y']
        _,blocks,edges,_=get_design(w)
        for b in (0,.25,.75,1):
            for s in range(12):
                r=random.Random(s)
                x=make(w,blocks,r,b)
                fixed=set(range(len(w)))-{i for group in blocks for i in group}
                self.assertTrue(all(w[i]==x[i] for i in fixed))
                for group in blocks:
                    self.assertEqual(Counter(w[i] for i in group),Counter(x[i] for i in group))
    def test_positive_control_picks_similar_when_available(self):
        x=make(['zz','aa','za'],[[1,2]],random.Random(9),1)
        self.assertEqual(x,['zz','za','aa'])

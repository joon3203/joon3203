import unittest
from h04_segmentation import group,COMBINATIONS
from h04_position import fit, gain_score

class SegmentationTests(unittest.TestCase):
    def test_longest_first_and_lossless(self):
        w='ckheeaiin'
        out=group(w,COMBINATIONS['extended'])
        self.assertEqual(out,('ckh','ee','a','iin'))
        self.assertEqual(''.join(out),w)
        self.assertEqual(group(w,COMBINATIONS['connected']),('ckh','e','e','a','i','i','n'))
    def test_scoring_treats_connected_codes_as_single_units(self):
        w=('ch','a','iin')
        p,q,_=fit([('f1','1','train','inner',w)]*100)
        self.assertGreater(gain_score(w,'inner',p,q,38),0)
        self.assertLess(gain_score(w[::-1],'inner',p,q,38),0)

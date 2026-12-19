import unittest
from paired_transcriptions import common

class MatchTests(unittest.TestCase):
    def test_rejects_mismatched_slot_count_or_mask(self):
        self.assertEqual(common(['a'],['b','c'])[0],'length')
        self.assertEqual(common(['a',None],['b','c'])[0],'mask')
    def test_uses_intersection_of_movable_edge_sets(self):
        z=['a','ab','ab','ab','d','f','g','j']
        i=['a','ab','cc','c','d','f','g','j']
        status,value=common(z,i)
        self.assertEqual(status,'eligible')
        self.assertNotIn(0,value[0])
        self.assertIn(6,value[0])

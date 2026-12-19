import unittest
from historical_controls import words, fill
class HistoricalControls(unittest.TestCase):
    def test_normalization(self):
        self.assertEqual(words("À l’éra Hæc cœli; 14."),["a","l","era","haec","coeli"])
    def test_mask(self):
        template=[["old",None,"old"],["old",None]]
        self.assertEqual(fill(template,[("a",0),("b",1),("c",2)]),
                         [(["a",None,"b"],[0,None,1]),(["c",None],[2,None])])

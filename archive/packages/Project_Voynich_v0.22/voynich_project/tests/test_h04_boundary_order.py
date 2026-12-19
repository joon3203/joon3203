import unittest

from h04_boundary_order import permute, scores


class BoundaryOrderTests(unittest.TestCase):
    def test_exact_token_counts(self):
        words = ['abba', 'hello', 'test', 'woooords'] * 5
        mixed = permute(words, 332)
        self.assertEqual(mixed, permute(words, 332))
        self.assertEqual(list(map(sorted, words)), list(map(sorted, mixed)))
        self.assertNotEqual(words, mixed)

    def test_index_baseline_is_same(self):
        result = scores(['aaa', 'aaab', 'abcde']*10, ['xxx', 'ayyz', 'abcde'])
        self.assertAlmostEqual(result['original']['index_loss'],result['null']['index_loss'])

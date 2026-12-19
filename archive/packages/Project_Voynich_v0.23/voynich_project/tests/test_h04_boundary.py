import unittest

from h04_boundary import fit, predict, scores


class BoundaryTests(unittest.TestCase):
    def test_prefix_identical_despite_different_end_labels(self):
        model = fit(['aba', 'abba'])
        # 'ab' is the same observed prefix in 'ab' and 'abc'; no future input.
        self.assertEqual(predict(model, 1, 'ab'[1]), predict(model, 1, 'abc'[1]))
        self.assertEqual(*predict(model, 1, 'z'))

    def test_known_signal(self):
        data = ['aba', 'abba'] * 100
        result = scores(data, ['aba', 'abba'])
        self.assertEqual(result['n'], 7)
        self.assertGreater(result['gain'], 0)

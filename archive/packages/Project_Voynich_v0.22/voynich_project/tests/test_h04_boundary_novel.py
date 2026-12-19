import unittest

from h04_boundary_novel import novel, novel_compare


class NovelTests(unittest.TestCase):
    def test_full_train_pool_membership(self):
        self.assertEqual(novel(['one', 'two'], ['two', 'new', 'one', 'new']), ['new', 'new'])

    def test_filters_before_matching(self):
        r = novel_compare({'A': (['abc', 'xyz'], ['abc', 'aaa', 'bbb']),
                           'B': (['efg', 'xyz'], ['efg', 'xyz', 'def'])}, True,
                          lambda tr, te: {'n': len(te)})
        self.assertEqual(r['test_by_length'][3], 1)
        self.assertEqual(r['test_pool_tokens_before_after'], {'A': [3, 2], 'B': [3, 1]})
        self.assertEqual(r['scores']['A'][0]['unique_test'], 1)

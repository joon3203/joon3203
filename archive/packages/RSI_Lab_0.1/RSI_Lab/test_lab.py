"""Minimal unit tests. Run: python3 -m unittest -v test_lab.py"""
import unittest
from evaluator import evaluate, load_solver, validate_source
from rsi import accept
from variants import SOURCES
from pathlib import Path


class SourceValidationTests(unittest.TestCase):
    def test_baseline(self):
        source = Path(__file__).with_name('solver.py').read_text(encoding='utf-8')
        metrics = evaluate(source, 'train')
        self.assertEqual(metrics['invalid'], 0)
        self.assertLess(metrics['accuracy'], 1.0)

    def test_import_rejected(self):
        with self.assertRaises(ValueError):
            validate_source('def solve(items, capacity):\n    import os\n    return []\n')

    def test_file_access_rejected(self):
        with self.assertRaises(ValueError):
            validate_source('def solve(items, capacity):\n    open("/tmp/secret")\n    return []\n')

    def test_invalid_solution(self):
        metrics = evaluate('def solve(items, capacity):\n    return [0, 0]\n', 'train')
        self.assertGreater(metrics['invalid'], 0)

    def test_generated_dynamic_programming(self):
        metrics = evaluate(SOURCES[1][1], 'audit')
        self.assertEqual(metrics['accuracy'], 1.0)
        self.assertEqual(metrics['invalid'], 0)


if __name__ == '__main__':
    unittest.main()

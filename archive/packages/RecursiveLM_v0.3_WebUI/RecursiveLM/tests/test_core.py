import unittest
import torch
from rsi_lm import Config, GPT, collate, encode_example, all_tasks, partition, save, load
from pathlib import Path
from tempfile import TemporaryDirectory


class CoreTests(unittest.TestCase):
    def test_splits_nonempty_and_disjoint(self):
        x = [set(all_tasks(s)) for s in ('train','val','test')]
        assert all(x)
        assert sum(map(len, x)) == 100
        assert all(not x[i].intersection(x[j]) for i in range(3) for j in range(i+1,3))

    def test_label_alignment(self):
        x, y = encode_example('Q: 2+3=\nA:', '5\n', 64)
        self.assertEqual(len(x), len(y))
        self.assertEqual(sum(t != -100 for t in y), 2)
        self.assertEqual(y[-2:], [53, 10])

    def test_model_training_and_serialization(self):
        device = torch.device('cpu')
        model = GPT(Config(d_model=32, heads=4, layers=1, context=32))
        x, y = collate([('Q: 2+3=\nA:', '5\n'),('P:', ' 2+3\n')], 32, device)
        _, loss = model(x,y)
        self.assertTrue(torch.isfinite(loss))
        loss.backward()
        with TemporaryDirectory() as temp:
            name = Path(temp) / 'm.pt'
            save(name, model, {'generation':0})
            loaded, meta = load(name, device)
            self.assertEqual(meta['generation'], 0)
            self.assertTrue(torch.allclose(loaded.emb.weight, model.emb.weight))

if __name__ == '__main__':
    unittest.main()

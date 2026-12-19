import unittest
from engine import *
class Check(unittest.TestCase):
    def test_future(self):
        a=Replay();b=Replay()
        b.a[221:,0:4]*=2;b.x=features(b.a)
        np.testing.assert_array_equal(a.preview(),b.preview())
    def test_step(self):
        a=Replay()
        before=a.preview();i=a.i
        old=[p.copy() for p in a.m.weights()]
        row=a.step('up')
        self.assertEqual(row['date'],a.days[i+1])
        self.assertEqual(row['po'],before[1])
        self.assertAlmostEqual(row['net'],100*(a.a[i+1,3]/a.a[i+1,0]-1)-.2)
        self.assertTrue(any((p!=q).any() for p,q in zip(old,a.m.weights())))
    def test_pair(self):
        a=Replay()
        for x in ['up','pass','down']:a.step(x)
        s=score(a.rows)
        self.assertEqual((s['paired'],s['human_trades']['count']),(2,1))
    def test_replay(self):
        a=Replay()
        while a.i<len(a.a)-1:a.step()
        self.assertEqual(len(a.rows),826)
        with self.assertRaises(StopIteration):a.step()
    def test_gradient(self):
        m=Model()
        x=features(load(SAMPLE)[1])[:20]
        y=np.array([1,0],dtype='float32')
        p=m.predict(x)
        m.learn(y)
        d=m.predict(x)
        self.assertTrue(d[0]>p[0] and d[1]<p[1])
if __name__=='__main__': unittest.main()

import unittest
try:
    from tracking import Tracker
except ImportError:
    Tracker=None

def bar(x,y=10,color='red'):
    return {'color':color,'box':[x,y,40,5]}

@unittest.skipUnless(Tracker,'requires scipy')
class Tracking(unittest.TestCase):
    def test_crossing(self):
        t=Tracker()
        for i in range(9):
            a,b=bar(10+8*i),bar(78-8*i)
            t.update([b,a] if i%2 else [a,b],20)
            self.assertEqual([a['id'],b['id']],[1,2])
    def test_occlusion(self):
        t=Tracker()
        t.update([bar(10)],20)
        t.update([bar(14,12)],20)
        t.update([],20)
        t.update([],20)
        d=t.update([bar(26,18)],20)[0]
        self.assertEqual(d['id'],1)
        self.assertEqual(d['forecast'][-1],[38,24])
        self.assertEqual(d['gap'],2)
    def test_color_and_expiry(self):
        t=Tracker(max_gap=1)
        t.update([bar(0)],10)
        self.assertEqual(t.update([bar(0,color='blue')],10)[0]['id'],2)
        t.update([],10)
        self.assertEqual(t.update([bar(0)],10)[0]['id'],3)
    def test_far_object(self):
        t=Tracker()
        t.update([bar(0)],10)
        self.assertEqual(t.update([bar(200)],10)[0]['id'],2)

import unittest,time
from unittest.mock import patch
from monitor import gate,mark,read_positions,numeric
from app import Lab
from core import Feed

class Monitor(unittest.TestCase):
    @patch('monitor.call')
    def test_portfolio(self,c):
        c.return_value={'result':dict(items=[dict(symbol='AAA',currency='USD',marketCountry='US',quantity='3',averagePurchasePrice='10',lastPrice='11'),dict(marketCountry='KR')])}
        p=read_positions('key','3')
        self.assertEqual(c.call_args.kwargs['account'],'3')
        self.assertEqual(len(p['items']),1)
        f=Feed('AAA')
        t=time.time()
        f.data['tick']=dict(ts=t,price=12)
        self.assertEqual(mark(p,{'AAA':f},t)['items'][0]['pnl'],6)
        self.assertEqual(mark(p,{'AAA':f},t+5)['items'][0]['pnl'],3)
        self.assertEqual(mark(p,{},t+35)['items'],[])
    def test_gate(self):
        w=dict(ai=True,entry=10,net=.5)
        l=dict(ai=True,entry=10,net=-1)
        self.assertIn('검증 중',gate([w]*999))
        self.assertIn('미달',gate([w]*899+[l]*101))
        self.assertIn('충족',gate([w]*900+[l]*100))
        self.assertIn('미달',gate([w]*900+[dict(l,net=-6)]*100))
        self.assertIn('누락',gate([w]*1000+[dict(w,net=None)]))
        self.assertIn('제외',gate([w]*1000,True))
        self.assertIn('검증 중',gate([dict(w,ai=False)]*1000))
    def test_subscriptions(self):
        lab=Lab()
        lab.watch=['AAA']
        lab.port['items']=[dict(symbol='BBB'),dict(symbol='AAA')]
        self.assertEqual(lab.desired(),['AAA','BBB'])
        self.assertEqual(lab.watch,['AAA'])
    def test_invalid_screen(self):
        self.assertIsNone(numeric(b'not a png'))
    def test_ai_and_holdings_separate(self):
        lab=Lab(False,1)
        lab.watch=['TEST']
        lab.state=dict(quotes=[dict(symbol='HELD',move=3,spread=.1),dict(symbol='TEST',move=2,spread=.1)])
        with patch('app.astra',return_value={}) as ai,patch('app.time.sleep'):
            lab.research('dummy')
            ai.assert_called_once_with('TEST','dummy')

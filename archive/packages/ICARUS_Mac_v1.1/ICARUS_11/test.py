import unittest,json,time
from unittest.mock import patch
from datetime import datetime,timezone
from broker import ticket,submit,phrase,ranking,astra,accounts
from app import Lab
from core import Paper,quote,stats

class Tests(unittest.TestCase):
    @patch('broker.call')
    def test_ranking(self,c):
        c.return_value={'result':{'items':[{'stock':{'symbol':'XYZ'}}]*2}}
        self.assertEqual(ranking('test'),['XYZ'])
        self.assertIn('TOP_GAINERS',c.call_args.args[0])
    @patch('broker.call')
    def test_ai(self,c):
        a=dict(type='output_text',text='CLEAR\n검증',annotations=[])
        c.return_value=dict(status='completed',output=[dict(content=[a])])
        self.assertEqual(astra('TEST','x')['verdict'],'UNKNOWN')
        a['annotations']=[dict(type='url_citation',url='https://www.sec.gov/example')]
        self.assertEqual(astra('TEST','x')['verdict'],'CLEAR')
        self.assertEqual(c.call_args.args[2]['model'],'gpt-6.3-astra')
    @patch('broker.call')
    def test_order(self,c):
        c.return_value={'result':[{'accountSeq':3}]}
        self.assertEqual(accounts('x'),['3'])
        c.reset_mock()
        for side in ('BUY','SELL'):
            o=ticket('TEST',side,'12.50')
            with self.assertRaises(PermissionError): submit('x','3',o,'')
            submit('x','3',o,phrase(o,'3'))
        self.assertEqual(c.call_count,2)
        self.assertEqual(c.call_args.args[2]['orderType'],'LIMIT')
        self.assertEqual(c.call_args.args[3],'3')
    @patch('broker.call',side_effect=TimeoutError())
    def test_no_retry(self,c):
        o=ticket('TEST','BUY','2')
        with self.assertRaises(TimeoutError): submit('x','3',o,phrase(o,'3'))
        c.assert_called_once()
    def test_bounds(self):
        for p in ['0','26','NaN','1e2','-2','10.123']:
            with self.assertRaises(ValueError): ticket('XYZ','BUY',p)
    def test_stale(self):
        self.assertIsNone(quote(dict(book=dict(ts=90),tick=None),100))
    def test_paper(self):
        p=Paper()
        for i in range(12):
            q=dict(symbol='XYZ',ask=10+i*.01,bid=9.99+i*.01,spread=.1,imb=.2,price=10)
            p.step(100+i,[q],{})
            self.assertIsNone(p.pos)
        p.step(112,[q],{'XYZ':dict(at=112,verdict='CLEAR')})
        self.assertEqual(p.pos['entry'],10.11)
        p.step(113,[],{})
        self.assertEqual(stats(p.rows)['missing'],1)
    @patch('websockets.sync.client.connect')
    def test_stream(self,c):
        lab=Lab()
        lab.watch=['XYZ']
        w=c.return_value.__enter__.return_value
        topics=['trade:us:XYZ','orderbook:us:XYZ']
        stamp=datetime.now(timezone.utc).isoformat()
        w.recv.side_effect=[json.dumps(dict(type='subscriptions',subscribed=topics)),
            json.dumps(dict(type='message',topic=topics[0],data=dict(price='12',volume='8',timestamp=stamp))),
            json.dumps(dict(type='message',topic=topics[1],data=dict(timestamp=stamp,asks=[dict(price='12',volume=3)],bids=[dict(price='11',volume=4)]))),KeyboardInterrupt()]
        with self.assertRaises(KeyboardInterrupt): lab.socket('fake')
        self.assertEqual(quote(lab.feeds['XYZ'].snapshot(),time.time())['price'],12)
        self.assertEqual(json.loads(w.send.call_args.args[0])[0]['codes'],['XYZ'])
if __name__=='__main__': unittest.main()

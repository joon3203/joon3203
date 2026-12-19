from app import Feed
import unittest,json
from unittest.mock import patch
from datetime import datetime,timezone
class Test(unittest.TestCase):
 def test_stream(self):
    feed=Feed('AAPL')
    with patch('websockets.sync.client.connect') as connect:
        ws=connect.return_value.__enter__.return_value
        ws.recv.side_effect=[json.dumps(dict(type='subscriptions',subscribed=['trade:us:AAPL','orderbook:us:AAPL'])),
          json.dumps(dict(type='message',topic='orderbook:us:AAPL',data=dict(timestamp=datetime.now(timezone.utc).isoformat(),asks=[dict(price='12',volume='2')],bids=[dict(price='11',volume='4')]))),KeyboardInterrupt()]
        with self.assertRaises(KeyboardInterrupt): feed.run('dummy')
        self.assertEqual(json.loads(ws.send.call_args.args[0])[1],dict(type='orderbook:us',codes=['AAPL']))
        self.assertEqual(feed.snapshot()['book']['ask'],12)
        feed.frame(dict(type='message',topic='orderbook:us:AAPL',data={}))
        self.assertIsNone(feed.snapshot()['book'])
 def test_reject(self):
    with self.assertRaises(PermissionError): Feed('AAPL').frame(dict(type='subscriptions',subscribed=[]))
if __name__=='__main__': unittest.main()

import fcntl
import json
import os
import plistlib
import tempfile
import unittest
from pathlib import Path
from urllib.error import HTTPError
from unittest.mock import patch
import ai,creds,daily,mac

URL='https://www.sec.gov/report'
def result():
    items=[dict(symbol=s,stance=2,confidence=.8,reason='실적',links=[u]) for s,u in
           [('A',URL),('B','https://invalid.example/'),('C',URL)]]
    return dict(status='completed',usage=dict(input_tokens=123,output_tokens=44),output=[
        dict(type='web_search_call',status='completed',action=dict(type='search',sources=[dict(type='url',url=URL)])),
        dict(type='message',role='assistant',content=[dict(type='output_text',text=json.dumps(dict(items=items)))])])


class ResearchTests(unittest.TestCase):
    def setUp(self):
        mode=patch('ai.settings',return_value=dict(mode='api',batches=12))
        mode.start()
        self.addCleanup(mode.stop)
        self.session=ai.Research('private')
        self.session.limit=2
        self.briefs=[dict(symbol='A',name='name',account='sensitive',qty=2345,avg=4321),dict(symbol='B')]

    def judge(self):
        return ai.judge('US',self.briefs,5,'2026-12-18',self.session,lambda *a:None)

    @patch('broker.call')
    def test_search_and_privacy(self,call):
        call.return_value=result()
        v=self.judge()
        self.assertEqual(v['A']['stance'],2)
        self.assertEqual(v['B']['stance'],0)
        self.assertNotIn('C',v)
        self.assertEqual(call.call_args.args[0],'https://api.openai.com/v1/responses')
        body=call.call_args.kwargs['body']
        self.assertFalse(body['store'])
        self.assertEqual(body['include'],['web_search_call.action.sources'])
        self.assertTrue(body['text']['format']['strict'])
        for val in ('sensitive','2345','4321','private'):
            self.assertNotIn(val,json.dumps(body))
        self.assertNotIn('private',str(self.session.status()))
        self.assertEqual(self.session.inputs,123)

    @patch('broker.call')
    def test_budget(self,call):
        self.session.limit=1
        call.return_value=result()
        self.briefs.extend([dict(symbol=str(i)) for i in range(10)])
        self.assertEqual(self.judge()['A']['stance'],2)
        self.assertEqual(call.call_count,1)
        self.assertTrue(self.session.failure)

    @patch('broker.call')
    def test_missing_sources(self,call):
        r=result()
        r['output'].pop(0)
        call.return_value=r
        self.assertEqual(self.judge()['A']['stance'],0)

    @patch('broker.call')
    def test_429(self,call):
        call.side_effect=HTTPError('url',429,'private',{},None)
        self.assertEqual(self.judge(),{})
        self.assertEqual(self.session.failure,'OpenAI HTTP 429')
        call.assert_called_once()

    @patch('broker.call')
    def test_bad_response(self,call):
        call.return_value=dict(status='incomplete')
        self.assertEqual(self.judge(),{})
        self.assertTrue(self.session.failure)

    @patch('creds._kr',return_value=None)
    @patch.dict(os.environ,{'OPENAI_API_KEY':''})
    def test_missing_key(self,kr):
        self.assertIsNone(ai.client())

    @patch.dict(os.environ,{'OPENAI_API_KEY':'secret','ICARUS_GPT_BATCHES':'0'})
    @patch('broker.call')
    def test_no_paid_calls(self,call):
        self.session=ai.client()
        self.assertEqual(self.judge(),{})
        call.assert_not_called()

    def test_lock(self):
        with tempfile.TemporaryDirectory() as tmp,patch.object(daily,'DIR',Path(tmp)),patch('daily.main') as main:
            with (Path(tmp)/'run.lock').open('a') as f:
                fcntl.flock(f,fcntl.LOCK_EX)
                with self.assertRaises(SystemExit): daily.guarded(['--quiet'])
                main.assert_not_called()

    @patch.dict(os.environ,{'OPENAI_API_KEY':'secret-key','PATH':'/tmp/abc & def'})
    def test_scheduler(self):
        content=creds.plist(22,40)
        job=plistlib.loads(content.encode())
        self.assertNotIn('secret-key',content)
        self.assertEqual(job['ProgramArguments'][-2:],['--auto','--quiet'])
        self.assertNotIn('manual.py',content)

    def test_detach(self):
        with tempfile.TemporaryDirectory() as tmp,patch.object(mac,'LOG',Path(tmp)/'auto.log'),patch('mac.running',return_value=False),patch('mac.tell'),patch('mac.subprocess.Popen') as proc:
            mac.launch(['--analyze'])
            self.assertTrue(proc.call_args.kwargs['start_new_session'])
            self.assertIn('--quiet',proc.call_args.args[0])
            self.assertEqual(proc.call_args.kwargs['stdin'],mac.subprocess.DEVNULL)

import io
import json
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import ai
import codex_cli as cli
import mac


class Codex(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name)
        for obj,key,value in [(ai,'PREFS',self.root/'preferences.json'),(cli,'BIN',self.root/'codex'),
                              (cli,'HOME',self.root/'private'),(mac,'PLIST',self.root/'job.plist')]:
            p=patch.object(obj,key,value)
            p.start()
            self.addCleanup(p.stop)
        self.logs=[]
        self.fake("""import json,os,sys
if 'status' in sys.argv:
    print('Logged in using ChatGPT',file=sys.stderr)
    sys.exit(0)
assert 'OPENAI_API_KEY' not in os.environ and 'ICARUS_TOSS_SECRET' not in os.environ
assert '--search' in sys.argv and 'read-only' in sys.argv and '--ignore-user-config' in sys.argv
assert 'private-balance' not in sys.stdin.read()
url='https://www.sec.gov/test'
print(json.dumps(dict(type='item.completed',item=dict(type='web_search',action=dict(type='open_page',url=url)))))
print(json.dumps(dict(type='turn.completed',usage=dict(input_tokens=14,output_tokens=7))))
with open(sys.argv[sys.argv.index('--output-last-message')+1],'w') as f:
    json.dump(dict(items=[dict(symbol='A',stance=1,reason='test',links=[url],confidence=.8),
                          dict(symbol='B',stance=-2,reason='bad',links=['https://example.com'],confidence=.9)]),f)
""")

    def fake(self,source):
        cli.BIN.write_text('#!/usr/bin/env python3\n'+source)
        cli.BIN.chmod(0o700)

    def run_batch(self,session):
        return ai.judge('US',[dict(symbol='A',account='private-balance'),dict(symbol='B')],5,'2026-12-18',session,self.logs.append)

    @patch.dict(os.environ,{'OPENAI_API_KEY':'paid','ICARUS_TOSS_SECRET':'private'})
    @patch('broker.call')
    @patch('creds.openai_key')
    def test_default_subprocess(self,key,api):
        session=ai.client()
        result=self.run_batch(session)
        self.assertEqual(result['A']['stance'],1)
        self.assertEqual(result['B']['stance'],0)
        self.assertEqual((session.inputs,session.outputs,session.searches),(14,7,1))
        self.assertEqual(session.status()['provider'],'Codex')
        key.assert_not_called()
        api.assert_not_called()

    @patch('creds.openai_key')
    def test_api_login_rejected(self,key):
        self.fake("print('Logged in using an API key')")
        self.assertIsNone(ai.client())
        key.assert_not_called()

    @patch('creds.openai_key')
    def test_missing_exe(self,key):
        cli.BIN.unlink()
        self.assertIsNone(ai.client())
        key.assert_not_called()

    @patch('broker.call')
    def test_no_fallback(self,api):
        session=ai.client()
        self.fake("import sys; print('secret error');sys.exit(1)")
        self.assertFalse(self.run_batch(session))
        self.assertNotIn('secret error',str(self.logs))
        api.assert_not_called()

    def test_timeout(self):
        session=ai.client()
        with patch('codex_cli.execute',side_effect=subprocess.TimeoutExpired('codex',1)):
            self.assertFalse(self.run_batch(session))
            self.assertIn('시간 초과',session.failure)

    def test_trusted_events_only(self):
        events=[dict(type='item.completed',item=dict(type='agent_message',text='https://unverified.com')),
                dict(type='item.completed',item=dict(type='web_search',results=[dict(url='https://www.sec.gov/r'),dict(url='file:///bad')])),
                dict(type='turn.completed')]
        self.assertEqual(cli.parse_events('\n'.join(map(json.dumps,events)),ai.Research(None)),{'https://www.sec.gov/r'})

    def test_explicit_paid_choice(self):
        ai.update(mode='api')
        ai.update(batches=1)
        with patch('creds.openai_key',return_value='paid'):
            self.assertEqual(ai.client().status()['provider'],'OpenAI')
            self.assertEqual(ai.settings(),dict(mode='api',batches=1))
        ai.update(mode='off')
        self.assertIsNone(ai.client())

    def test_bad_package(self):
        cli.BIN.unlink()
        with patch('codex_cli.urlopen',return_value=io.BytesIO(b'broken')),patch('platform.machine',return_value='arm64'):
            with self.assertRaises(ValueError): cli.install()
        self.assertFalse(cli.BIN.exists())

    def test_old_schedule(self):
        mac.PLIST.write_bytes(plistlib.dumps(dict(ProgramArguments=['/old/daily.py'])))
        self.assertTrue(mac.old_schedule())
        with patch('mac.choose',return_value='이전 예약 해제'),patch('creds.schedule') as schedule:
            mac.check_schedule()
            schedule.assert_called_once_with(False)
        mac.PLIST.write_text(mac.creds.plist(22,40))
        self.assertFalse(mac.old_schedule())

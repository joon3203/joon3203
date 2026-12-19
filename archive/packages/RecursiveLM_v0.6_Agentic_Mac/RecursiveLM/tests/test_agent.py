"""Agent and auto-pilot offline tests; no model weights / network / shell."""
import json
from pathlib import Path
import sys
import tempfile
import threading
import unittest
from unittest.mock import patch
from datetime import datetime, timedelta

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import agent_core as a
import web_app as web


class AgentCoreTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.w = patch.object(a, 'WORKSPACE', Path(self.tmp.name)/'workspace')
        self.s = patch.object(a, 'STATE', Path(self.tmp.name)/'state')
        self.p = patch.object(a, 'STRATEGY_PATH', Path(self.tmp.name)/'state'/'strategy.txt')
        for item in (self.w, self.s, self.p): item.start(); self.addCleanup(item.stop)

    def test_tools_file_history_and_check(self):
        res = a.do_tool('write_file', {'path':'todo/main.py', 'content':'print("hello")\n'})
        self.assertEqual(res['path'], 'todo/main.py')
        self.assertEqual(a.do_tool('check_python',{'path':'todo/main.py'})['valid'],True)
        a.do_tool('replace_text', {'path':'todo/main.py','old':'hello','new':'world'})
        self.assertIn('world', a.do_tool('read_file',{'path':'todo/main.py'})['content'])
        self.assertTrue(list((a.STATE/'versions').glob('*main.py-*.bak')))
        listed=a.do_tool('list_files',{})['files']
        self.assertEqual(listed[0]['path'],'todo/main.py')
        with self.assertRaises(ValueError):
            a.do_tool('replace_text',{'path':'todo/main.py','old':'NOPE','new':'x'})

    def test_reject_bad_writes_before_modification(self):
        with self.assertRaisesRegex(ValueError,'문법 오류'):
            a.do_tool('write_file',{'path':'broken.py','content':'def x('})
        self.assertFalse((a.WORKSPACE/'broken.py').exists())
        with self.assertRaisesRegex(ValueError,'JSON 문법 오류'):
            a.do_tool('write_file',{'path':'bad.json','content':'{not json}'})
        self.assertFalse((a.WORKSPACE/'bad.json').exists())

    def test_workspace_escape_and_symlinks(self):
        for bad in ('../../etc/passwd','/etc/passwd','nested/../out','../agent_state/memory.json'):
            with self.assertRaises(ValueError):a.safe_path(bad)
        a.ensure_workspace()
        (a.WORKSPACE/'escape').symlink_to(Path(self.tmp.name)/'outside')
        with self.assertRaises(ValueError):a.safe_path('escape/secret.txt')

    def test_json_command_normalization(self):
        self.assertEqual(a.json_action('```json\n{"tool":"list_files","args":{}}\n```')['tool'],'list_files')
        self.assertEqual(a.json_action('Sure. {"tool":"finish","args":{"summary":"ok"}}')['tool'],'finish')
        with self.assertRaises(ValueError):a.json_action('{"tool":"shell","args":{"cmd":"rm -rf"}}')

    def test_model_tools_actually_create_file(self):
        replies=iter([
            '{"tool":"write_file","args":{"path":"demo.py","content":"print(123)"}}',
            '{"tool":"check_python","args":{"path":"demo.py"}}',
            '{"tool":"finish","args":{"summary":"파일 생성 및 문법 검사 완료"}}'])
        result=a.run_goal('간단한 파일을 생성해 줘.', lambda *args,**kwargs: next(replies),
                          lambda x:None, lambda:False, max_steps=5)
        self.assertEqual(result['status'], 'finished')
        self.assertEqual(result['changes'], 1)
        self.assertTrue((a.WORKSPACE/'demo.py').exists())
        self.assertTrue((a.STATE/'history.jsonl').exists())

    def test_invalid_model_json_stops(self):
        result=a.run_goal('파일을 생성해 줘.', lambda *args,**kwargs:'not json',lambda x:None,lambda:False)
        self.assertEqual(result['status'],'invalid_model_output')
        self.assertEqual(result['changes'],0)

    def test_strategy_tune_holdout_and_backups(self):
        strategy=a.DEFAULT_STRATEGY+'\nMAGICSTRATEGY'
        expected={'작업공간의 파일':'list_files','notes.txt':'read_file','main.py':'write_file',
                  'app.py':'check_python','프로젝트 파일':'list_files','draft.md':'read_file',
                  'README.md':'write_file','server.py':'check_python'}
        def fake_llm(messages, max_tokens=123, temperature=0):
            if messages[0]['content'].startswith('너는 도구 선택'):
                return json.dumps({'strategy':strategy}, ensure_ascii=False)
            if 'MAGICSTRATEGY' not in messages[0]['content']:
                return '{"tool":"finish","args":{"summary":"완료"}}'
            prompt=messages[-1]['content']
            for k,v in expected.items():
                if k in prompt:
                    return json.dumps({'tool':v,'args':{'path':'x.py'}},ensure_ascii=False)
            raise AssertionError(prompt)
        result=a.tune_strategy(fake_llm, lambda x:None, lambda:False)
        self.assertEqual(result['status'],'accepted')
        self.assertEqual(result['holdout_before'],0)
        self.assertEqual(result['holdout_after'],4)
        self.assertTrue(a.STRATEGY_PATH.exists())
        self.assertTrue(list((a.STATE/'versions').glob('strategy-*.txt')))


class FakeManager:
    def __init__(self):
        self.lock=threading.Lock();self.active=None;self.last=None;self.jobs=[]
    def begin(self, task, payload):
        with self.lock:
            self.jobs.append((task,payload))
        return len(self.jobs)


class AutopilotTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.manager=FakeManager()
        self.override=patch.object(web.Autopilot,'FILE',Path(self.tmp.name)/'pilot.json')
        self.override.start();self.addCleanup(self.override.stop)
        self.pilot=web.Autopilot(self.manager)

    def test_pilot_is_off_until_opt_in(self):
        self.assertFalse(self.pilot.tick())
        with self.assertRaises(ValueError):
            self.pilot.configure({'enabled':True,'goal':''})
        self.assertEqual(len(self.manager.jobs),0)

    def test_schedule_daily_cap_and_pause(self):
        conf={'enabled':True,'goal':'웹사이트 제작','model':'3b','steps':4,
              'interval_minutes':30,'max_daily':3,'auto_tune':True}
        self.pilot.configure(conf)
        now=datetime.now().astimezone()
        self.assertTrue(self.pilot.tick(now))
        self.assertFalse(self.pilot.tick(now+timedelta(minutes=2)))
        self.assertTrue(self.pilot.tick(now+timedelta(minutes=32)))
        self.assertTrue(self.pilot.tick(now+timedelta(minutes=65)))
        self.assertEqual(self.manager.jobs[-1][0],'tune')
        self.assertFalse(self.pilot.tick(now+timedelta(minutes=100)))
        self.pilot.configure({**conf,'enabled':False})
        self.assertFalse(self.pilot.tick(now+timedelta(days=1)))


if __name__=='__main__':unittest.main()

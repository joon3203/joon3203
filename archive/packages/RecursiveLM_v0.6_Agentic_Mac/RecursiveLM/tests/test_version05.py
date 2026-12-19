"""Regression tests for v0.5: chat model choice, honest scope, and API routing.
Runs offline with fake LLM, without fetching Hugging Face weights.
"""
import json
from http.server import ThreadingHTTPServer
from pathlib import Path
import sys
import threading
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import Request, urlopen

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import pretrained_rsi as lm
import web_app


class ModelSelectionTests(unittest.TestCase):
    def test_approved_chat_models(self):
        self.assertEqual(set(lm.CHAT_MODELS), {'0.5b', '1.5b', '3b', 'coder7b'})
        self.assertEqual(lm.CHAT_MODELS['3b'], 'Qwen/Qwen2.5-3B-Instruct')

    def test_chat_system_describes_actual_tools(self):
        messages = lm.chat_messages([{'role': 'user', 'content': '인터넷 검색해줘'}])
        self.assertEqual(messages[0]['role'], 'system')
        self.assertIn('검색 도구', messages[0]['content'])
        self.assertIn('덧셈', messages[0]['content'])
        self.assertEqual(messages[-1]['content'], '인터넷 검색해줘')

    def test_chat_job_uses_requested_base_not_research_adapter(self):
        manager = web_app.JobManager()
        manager.active = {'id': 1, 'type': 'chat', 'status': 'running',
                          'stage': '작업 준비 중', 'logs': [], 'result': None,
                          'started': '', 'finished': None, 'error': None}
        manager._chat_model = lambda job_id, model_key: ('fake-tokenizer', 'fake-model')
        manager._research_model = lambda job_id: self.fail('Chat must not load RSI research model')
        with patch.object(lm, 'respond', return_value='검색 연결은 없지만 설명할 수 있습니다.') as fake:
            manager._execute(1, 'chat', {'model': '3b',
                              'messages': [{'role':'user','content':'검색해줘'}],
                              'max_tokens': 256})
        self.assertEqual(manager.last['status'], 'done')
        self.assertEqual(manager.last['result']['model'], '3b')
        self.assertIn('검색 연결', manager.last['result']['answer'])
        self.assertEqual(fake.call_args.kwargs['max_new_tokens'], 256)
        self.assertEqual(fake.call_args.args[2][0]['role'], 'system')


class WebAPIVersionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manager = web_app.MANAGER
        web_app.MANAGER = web_app.JobManager()
        cls.server = ThreadingHTTPServer(('127.0.0.1', 0), web_app.Handler)
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        cls.thread.join(timeout=2)
        web_app.MANAGER = cls.manager

    def request(self, path, data=None):
        address = f'http://127.0.0.1:{self.server.server_port}'
        if data is None:
            req = Request(address + path)
        else:
            req = Request(address + path, json.dumps(data).encode(),
                          {'Content-Type': 'application/json', 'Origin': address})
        try:
            with urlopen(req, timeout=3) as res:
                return res.status, json.load(res)
        except HTTPError as e:
            return e.code, json.load(e)

    def test_health_version(self):
        self.assertEqual(self.request('/api/health'), (200, {'ok': True, 'version': '0.6'}))

    def test_invalid_model_rejected_before_loading(self):
        code, data = self.request('/api/chat', {
            'messages': [{'role': 'user', 'content': 'hello'}],
            'model': 'untrusted/custom-model'})
        self.assertEqual(code, 400)
        self.assertIn('error', data)

    def test_chat_model_key_passthrough(self):
        def fake_begin(task, params):
            self.assertEqual(task, 'chat')
            self.assertEqual(params['model'], '3b')
            return 123
        with patch.object(web_app.MANAGER, 'begin', side_effect=fake_begin):
            code, result = self.request('/api/chat', {
                'messages': [{'role': 'user', 'content': 'hello'}],
                'model': '3b', 'max_tokens': 256})
        self.assertEqual(code, 202)
        self.assertEqual(result['job_id'], 123)

if __name__ == '__main__':
    unittest.main()

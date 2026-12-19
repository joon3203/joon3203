"""Lightweight HTTP and regression tests (no model downloads needed)."""
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import sys
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import torch
from web_app import Handler, JobManager, clipped_int
from pretrained_rsi import chat_input_ids, respond, batch_for


class FakeTokenizer:
    pad_token_id = 0
    eos_token_id = 7

    def apply_chat_template(self, messages, tokenize=False, add_generation_prompt=True):
        assert tokenize is False
        return 'USER:'+messages[-1]['content']+'\nASSISTANT:'

    def __call__(self, text, return_tensors=None, add_special_tokens=None):
        assert return_tensors == 'pt' and add_special_tokens is False
        return {'input_ids': torch.tensor([[1, 2, 3]]),
                'attention_mask': torch.tensor([[1, 1, 1]])}

    def decode(self, ids, skip_special_tokens=False):
        return 'fixed'

    def encode(self, txt, add_special_tokens=False):
        return [1,2,3]


class FakeModel(torch.nn.Module):
    def __init__(self):
        super().__init__()
        self.x=torch.nn.Parameter(torch.zeros(1))
        self.received=None

    def generate(self, input_ids=None, attention_mask=None, **kwargs):
        assert isinstance(input_ids,torch.Tensor) and input_ids.ndim==2
        assert isinstance(attention_mask,torch.Tensor)
        self.received=input_ids
        return torch.cat([input_ids, torch.tensor([[4,5]])],1)


class TokenizationTests(unittest.TestCase):
    def test_transformers5_shape_regression(self):
        tok=FakeTokenizer();model=FakeModel()
        self.assertEqual(respond(tok,model,[{'role':'user','content':'hello'}]), 'fixed')
        self.assertEqual(model.received.shape,(1,3))

    def test_training_batch_chat_template(self):
        tok=FakeTokenizer()
        batch=batch_for(tok,[(11,12),(17,18)],torch.device('cpu'))
        self.assertEqual(batch['input_ids'].shape,(2,7))
        self.assertTrue((batch['labels'][:,:3] == -100).all())
        self.assertEqual(batch['labels'][:,6].tolist(),[7,7])

    def test_limits(self):
        self.assertEqual(clipped_int({'steps':4},'steps',10,1,12),4)
        with self.assertRaises(ValueError):clipped_int({'steps':3000},'steps',10,1,12)


class APITests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        import web_app
        cls.old_manager=web_app.MANAGER
        web_app.MANAGER=JobManager()
        cls.server=ThreadingHTTPServer(('127.0.0.1',0),Handler)
        cls.port=cls.server.server_port
        cls.thread=threading.Thread(target=cls.server.serve_forever,daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        import web_app
        cls.server.shutdown();cls.server.server_close();cls.thread.join(5)
        web_app.MANAGER=cls.old_manager

    def url(self,path):return f'http://127.0.0.1:{self.port}'+path

    def request(self,path, data=None):
        if data is None:
            try:
                with urlopen(self.url(path),timeout=3) as resp:return resp.status,resp.read().decode()
            except HTTPError as e:return e.code,e.read().decode()
        payload=json.dumps(data).encode()
        req=Request(self.url(path),payload,{'Content-Type':'application/json','Origin':f'http://127.0.0.1:{self.port}'})
        try:
            with urlopen(req,timeout=3) as resp:return resp.status,resp.read().decode()
        except HTTPError as e:return e.code,e.read().decode()

    def test_static(self):
        status,html=self.request('/')
        self.assertEqual(status,200)
        self.assertIn('AI 채팅',html)
        self.assertIn('RSI 연구실',html)
        for path in ('/styles.css','/app.js'):
            status,data=self.request(path)
            self.assertEqual(status,200)
            self.assertTrue(len(data)>100)

    def test_health_and_status(self):
        status,body=self.request('/api/status')
        self.assertEqual(status,200)
        self.assertFalse(json.loads(body)['loaded'])
        self.assertEqual(json.loads(self.request('/api/health')[1])['ok'],True)

    def test_async_api_job(self):
        # Mock expensive model calls so HTTP queue can be exercised offline.
        import web_app, time
        manager=web_app.MANAGER
        real=manager._execute
        def fake_execute(job_id, task, payload):
            with manager.lock:
                manager.active['status']='done'
                manager.active['stage']='완료'
                manager.active['result']={'answer':'안녕하세요!'}
                manager.active['finished']='now'
                manager.last=manager.active
                manager.active=None
        manager._execute=fake_execute
        try:
            code,body=self.request('/api/chat',{'messages':[{'role':'user','content':'안녕'}]})
            self.assertEqual(code,202)
            job_id=json.loads(body)['job_id']
            for _ in range(100):
                state=json.loads(self.request('/api/status')[1])
                if state['last'] and state['last']['id']==job_id:break
                time.sleep(0.01)
            self.assertEqual(state['last']['result']['answer'],'안녕하세요!')
        finally:
            manager._execute=real

    def test_invalid_chat(self):
        status,body=self.request('/api/chat',{'messages':[]})
        self.assertEqual(status,400)
        self.assertIn('error',json.loads(body))

    def test_no_path_traversal(self):
        status,_=self.request('/not-found')
        self.assertEqual(status,404)


if __name__=='__main__': unittest.main()

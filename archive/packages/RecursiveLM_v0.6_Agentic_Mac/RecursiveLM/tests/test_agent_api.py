import json
from http.server import ThreadingHTTPServer
from pathlib import Path
import sys
import tempfile
import threading
import unittest
from unittest.mock import patch
from urllib.request import Request, urlopen
from urllib.error import HTTPError

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import web_app
import agent_core

class AgentApiTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp=tempfile.TemporaryDirectory()
        cls.workspace_patch=patch.object(agent_core, 'WORKSPACE',Path(cls.tmp.name)/'workspace')
        cls.state_patch=patch.object(agent_core,'STATE',Path(cls.tmp.name)/'state')
        cls.file_patch=patch.object(web_app.Autopilot,'FILE',Path(cls.tmp.name)/'autopilot.json')
        for x in (cls.workspace_patch,cls.state_patch,cls.file_patch):x.start()
        cls.original_manager=web_app.MANAGER;cls.original_pilot=web_app.PILOT
        web_app.MANAGER=web_app.JobManager()
        web_app.PILOT=web_app.Autopilot(web_app.MANAGER)
        cls.server=ThreadingHTTPServer(('127.0.0.1',0),web_app.Handler)
        cls.port=cls.server.server_port
        cls.thread=threading.Thread(target=cls.server.serve_forever,daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown();cls.server.server_close();cls.thread.join(5)
        web_app.MANAGER=cls.original_manager;web_app.PILOT=cls.original_pilot
        for x in (cls.workspace_patch,cls.state_patch,cls.file_patch):x.stop()
        cls.tmp.cleanup()

    def request(self, path, data=None):
        base=f'http://127.0.0.1:{self.port}'
        req=Request(base+path)
        if data is not None:
            req=Request(base+path,json.dumps(data).encode(),{'Content-Type':'application/json','Origin':base})
        try:
            with urlopen(req,timeout=4) as response:return response.status,json.load(response)
        except HTTPError as e:return e.code,json.load(e)

    def test_agent_endpoint_dispatch(self):
        with patch.object(web_app.MANAGER,'begin', return_value=77) as mock:
            code,body=self.request('/api/agent/start',{'goal':'웹 앱을 만들어줘','model':'3b','steps':8})
            self.assertEqual(code,202);self.assertEqual(body['job_id'],77)
            self.assertEqual(mock.call_args.args[0],'agent')
        code,_=self.request('/api/agent/start',{'goal':'x','model':'3b'})
        self.assertEqual(code,400)
        code,_=self.request('/api/agent/start',{'goal':'웹 앱을 만들어줘','model':'arbitrary'})
        self.assertEqual(code,400)

    def test_autopilot_api_persistence(self):
        config={'enabled':True,'goal':'웹사이트 만들어줘','model':'3b','steps':8,
                'interval_minutes':30,'max_daily':3,'auto_tune':False}
        code,result=self.request('/api/agent/autopilot',config)
        self.assertEqual(code,200)
        self.assertTrue(result['autopilot']['enabled'])
        code,result=self.request('/api/status')
        self.assertEqual(code,200)
        self.assertTrue(result['autopilot']['enabled'])
        self.assertTrue(web_app.Autopilot.FILE.exists())
        code,result=self.request('/api/agent/autopilot',{**config,'enabled':False})
        self.assertFalse(result['autopilot']['enabled'])

    def test_artifact_api(self):
        agent_core.do_tool('write_file', {'path':'notes.md','content':'hello'})
        self.assertEqual(self.request('/api/agent/files')[1]['files'][0]['path'],'notes.md')
        self.assertEqual(self.request('/api/agent/history')[1]['entries'],[])

if __name__=='__main__':unittest.main()

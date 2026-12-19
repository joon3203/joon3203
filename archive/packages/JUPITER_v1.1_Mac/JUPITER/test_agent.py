import os, tempfile, unittest, json, threading, http.client
from pathlib import Path
from unittest.mock import patch
import dashboard as d
import engine as e
import jupiter as j

class Agent(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        for p in (patch.object(j,'HOME',Path(temp.name)/'data'),patch.dict(os.environ,HOME=temp.name)):
            p.start()
            self.addCleanup(p.stop)
        self.desk=d.Desk()
        self.act=self.desk.action

    def test_flow(self):
        with patch.object(e,'model',side_effect=['{"steps":["할일 논문","할일 목록"]}','{"answer":"정리 완료"}']) as ai:
            plan=self.act('agent','논문')
            self.assertFalse(e.snapshot()['tasks'])
            result=self.act('approve',plan['token'])
            self.assertIn('논문',result['feedback'][1])
            self.assertEqual(ai.call_count,1)
            self.assertRaises(ValueError,self.act,'approve',plan['token'])
            self.assertEqual(self.act('approve',result['token'])['message'],'정리 완료')
            self.assertEqual(len(e.snapshot()['tasks']),1)

    def test_cancel(self):
        k=self.act('local','할일 A\n할일 B')['token']
        self.act('cancel',k)
        self.assertRaises(ValueError,self.act,'approve',k)
        self.assertFalse(e.snapshot()['tasks'])

    def test_stop(self):
        p=self.act('local','할일 A\n계산 0/0\n할일 B')
        self.assertIn('중단',self.act('approve',p['token'])['message'])
        self.assertEqual(len(e.snapshot()['tasks']),1)

    def test_tools(self):
        for s in ['AI 질문','잊기 1','터미널; ls','작성 ../a.md :: x','검색 x\u202ey','화면 분석']:
            with patch.object(e,'model',return_value=json.dumps(dict(steps=['할일 A',s]))):
                self.assertRaises(ValueError,self.act,'agent','test')
        self.assertFalse(e.snapshot()['tasks'])

    def test_offline(self):
        with patch.object(j,'ask') as ai:
            self.assertRaises(ValueError,self.act,'local','주피터, AI 질문')
            self.act('local','시간')
            ai.assert_not_called()

    def test_documents(self):
        j.command('작성 예제.csv :: 품명,금액\n식비,5000\n교통,1000')
        self.assertIn('평균 3000',j.command('통계 예제.csv'))
        self.assertRaises(FileExistsError,j.command,'작성 예제.csv :: x')
        self.assertIn('식비',j.command('읽기 예제.csv'))
        (e.workspace()/'link.txt').symlink_to(e.workspace()/'예제.csv')
        self.assertRaises(ValueError,e.read,'link.txt')
        self.assertRaises(ValueError,e.read,'../secret.md')

    def test_math(self):
        self.assertEqual(e.calc('-(4+5)*3**2'),'-81')
        for x in ['abs(4)','10**400','True','1e999']:
            self.assertRaises(ValueError,e.calc,x)

    def test_alert(self):
        with patch.object(e.time,'time',return_value=1000),patch.object(j,'run') as run:
            j.command('알림 1분 휴식')
            e.fire()
            run.assert_not_called()
            with patch.object(e.time,'time',return_value=1061):
                e.fire()
                e.fire()
                run.assert_called_once()
            j.command('완료 1')
            self.assertFalse(e.snapshot()['tasks'])

    def test_routines(self):
        self.act('routine','공부\n계산기 열어\n시간')
        self.assertIn('공부',e.snapshot()['routines'])
        self.act('remove','공부')
        self.assertFalse(e.snapshot()['routines'])

    def test_capture_cancel(self):
        with patch.object(j,'run') as r,patch.object(e,'model') as ai:
            p=self.act('screen','설명')
            r.assert_not_called()
            self.act('approve',p['token'])
            r.assert_called_once()
            ai.assert_not_called()

    def test_server(self):
        with d.server() as srv:
            threading.Thread(target=srv.serve_forever,daemon=True).start()
            try:
                for origin,key,status in [('https://example.org',srv.key,403),('http://'+srv.host,'',403),('http://'+srv.host,srv.key,200)]:
                    c=http.client.HTTPConnection(srv.host,timeout=3)
                    c.request('POST','/api',json.dumps(dict(op='state',s='')),{'Origin':origin,'X-Jupiter':key})
                    res=c.getresponse()
                    self.assertEqual(res.status,status)
                    res.read()
                    c.close()
            finally: srv.shutdown()

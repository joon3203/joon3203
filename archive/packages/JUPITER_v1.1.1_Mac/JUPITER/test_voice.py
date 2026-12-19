import http.client, json, threading, unittest
from unittest.mock import patch
import voice, dashboard

class Speech(unittest.TestCase):
    def test_prefix(self):
        self.assertTrue(voice.normalize('쥬피터야, 시간')['wake'])
        self.assertFalse(voice.normalize('오늘 주피터는')['wake'])
        self.assertEqual(voice.normalize('JUPITER!')['text'],'')
    def test_aliases(self):
        for s,t in [('주피터, 계산기를 열어 줘.','계산기 열어'),('지금 몇 시야?','시간'),
                    ('이십오 분 뒤에 공부 알려줘','알림 25분 공부'),('한 분 후에 쉬기','알림 1분 쉬기'),('25분 뒤에 스트레칭 알려줘.','알림 25분 스트레칭'),
                    ('음량을 30퍼센트로 맞춰줘','볼륨 30'),('할 일 목록 보여 줘','할일 목록'),
                    ('경북대를 검색해 줘','검색 경북대'),('할 일 미적분 복습','할일 미적분 복습')]:
            with self.subTest(s=s):self.assertEqual(voice.normalize(s)['command'],t)
    def test_free_text(self):
        self.assertEqual(voice.normalize('주피터, 왜 하늘은 파랄까?')['text'],'왜 하늘은 파랄까?')
    def test_bounds(self):
        for n in (0,6000,6401,960002):
            self.assertRaises(ValueError,voice.recognize,bytes(n))
    def test_disabled(self):
        with patch.object(voice,'STATUS','off'):
            self.assertRaises(ValueError,voice.recognize,bytes(32000))
    def test_serial(self):
        with patch.object(voice,'STATUS','ready'), voice.LOCK:
            self.assertRaises(ValueError,voice.recognize,bytes(32000))
    def test_endpoint(self):
        with dashboard.server() as srv,patch.object(voice,'STATUS','ready'),patch.object(voice,'decode',return_value=voice.normalize('주피터 시간')) as decoder,patch.object(dashboard.j,'command') as cmd:
            threading.Thread(target=srv.serve_forever,daemon=True).start()
            try:
                for key,n,status in [('wrong',32000,403),(srv.key,300,200),(srv.key,32000,200)]:
                    c=http.client.HTTPConnection(srv.host,timeout=4)
                    c.request('POST','/speech',bytes(n),{'Origin':'http://'+srv.host,'X-Jupiter':key,'Content-Type':'application/octet-stream'})
                    r=c.getresponse()
                    self.assertEqual(r.status,status)
                    raw=r.read()
                    if status==200:
                        data=json.loads(raw)
                        if n==300:self.assertIn('error',data)
                        else:self.assertEqual(data['command'],'시간')
                    c.close()
                decoder.assert_called_once()
                cmd.assert_not_called()
            finally:srv.shutdown()

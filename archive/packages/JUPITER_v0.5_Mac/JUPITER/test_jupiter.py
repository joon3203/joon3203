import unittest,tempfile
from unittest.mock import patch
from pathlib import Path
import jupiter as j

class Tests(unittest.TestCase):
    def test_notes(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(j,'HOME',Path(tmp)):
            j.command("기억 연구 '테스트'")
            self.assertIn('테스트',j.command('회상 연구'))
            self.assertIn('#1',j.command('기억 목록'))
            j.command('잊기 1')
            self.assertNotIn('테스트',j.command('기억 목록'))
    @patch('jupiter.run')
    def test_web(self,r):
        j.command('주피터, 유튜브 열어')
        r.assert_called_once_with(['/usr/bin/open','https://www.youtube.com/'])
    @patch('jupiter.run')
    def test_reject(self,r):
        for s in ['볼륨 101','사파리; ls','실행 rm','https://example.com']: j.command(s)
        r.assert_not_called()
    @patch('jupiter.run')
    def test_volume(self,r):
        j.command('볼륨 30')
        self.assertEqual(r.call_args.args[0][-1],'set volume output volume 30')
    @patch('jupiter.ask')
    def test_ai(self,a):
        j.command('질문')
        a.assert_not_called()
        j.command('AI 질문')
        a.assert_called_once_with('질문')
    @patch('jupiter.run')
    def test_apps(self,r):
        j.command('계산기 켜줘')
        r.assert_called_once_with(['/usr/bin/open','-a','Calculator'])
    @patch('jupiter.run',return_value='a\nb')
    def test_find(self,r):
        self.assertEqual(j.command('파일 찾기 보고서'),'a\nb')

import unittest,sys,tempfile,json
from unittest.mock import patch,Mock
from pathlib import Path
from types import SimpleNamespace
import voice, dashboard

class Recovery(unittest.TestCase):
    def test_bad_weights(self):
        with tempfile.TemporaryDirectory() as t:
            root=Path(t)
            (root/'config.json').write_text('{"n":1}')
            path=root/'weights.safetensors'
            path.write_bytes(b'x')
            def download(**args):
                if args.get('force_download'):
                    header=json.dumps({'w':{'data_offsets':[0,3]}}).encode()
                    path.write_bytes(len(header).to_bytes(8,'little')+header+b'abc')
                return t
            grab=Mock(side_effect=download)
            with patch.dict(sys.modules,huggingface_hub=SimpleNamespace(snapshot_download=grab)):
                self.assertEqual(voice.get_model(),t)
                self.assertEqual(voice.get_model(),t)
                self.assertEqual(grab.call_count,3)
    def test_error(self):
        with patch.multiple(voice,STATUS='warming',DETAIL='',BACKEND='mlx'),patch.dict(sys.modules,mlx_whisper=Mock()),patch.object(voice,'get_model',side_effect=ValueError('hf_fake https://invalid.example')),patch('builtins.print'):
            voice.prepare()
            d=dashboard.Desk().action('state','')
            self.assertEqual(d['voice'],'error')
            self.assertIn('ValueError',d['detail'])
            self.assertNotIn('hf_fake',d['detail'])
            self.assertNotIn('https',d['detail'])
    def test_cpu(self):
        engine=Mock()
        engine.transcribe.return_value=([SimpleNamespace(text='주피터 시간')],None)
        with patch.multiple(voice,CPU=None,BACKEND='cpu',STATUS='warming',DETAIL=''),patch.dict(sys.modules,faster_whisper=SimpleNamespace(WhisperModel=Mock(return_value=engine)),mlx_whisper=None):
            voice.prepare()
            self.assertEqual(voice.STATUS,'ready')
            self.assertEqual(voice.decode(bytes(32000))['command'],'시간')
    def test_retry(self):
        with patch.multiple(voice,STATUS='error',DETAIL='fail'),patch.dict(voice.os.environ,JUPITER_VOICE='1'),patch.object(voice.POOL,'submit') as call:
            for _ in range(2):dashboard.Desk().action('retry','')
            call.assert_called_once()

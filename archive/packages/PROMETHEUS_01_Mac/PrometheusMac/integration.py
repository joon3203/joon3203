"""Offline CPU/Metal integration test. No pre-trained parameters or research results."""
import run as r
from pathlib import Path
import tempfile
class Fake:
    def encode(self,s,**kw):
        suffix=s[-2:] in (' A',' B')
        text=s[:-2] if suffix else s
        return [ord(x)%60 for x in text[-8:]]+([60+int(s[-1]=='B')] if suffix else [])
r.check()
r.setup()
with tempfile.TemporaryDirectory() as t:
    r.out=Path(t)
    r.execute(r.tiny,Fake(),dict(test=True))
    assert len(list(r.out.glob('*/metrics.json')))==7
    assert len(list(r.out.glob('*/adapter.safetensors')))==6
    report=(r.out/'REPORT.md').read_text()
    r.execute(None,Fake(),dict(test=True))
    assert report==(r.out/'REPORT.md').read_text()
    print('integration passed')

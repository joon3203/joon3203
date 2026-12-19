"""Rerun without changing the reference files."""
import os,sys,tempfile,subprocess,csv
from pathlib import Path
from collections import Counter
if not __debug__ or sys.version_info<(3,10):
    raise SystemExit("Use Python 3.10+ without -O")
root=Path(__file__).resolve().parent
with tempfile.TemporaryDirectory() as tmp:
    for script in ('study.py','verify.py','losses.py'):
        subprocess.run([sys.executable,'-B',str(root/script)],cwd=tmp,check=True,
                       env=dict(os.environ,OUT=tmp,PYTHONOPTIMIZE='0'))
    def read(p):
        with p.open(encoding='utf-8',newline='') as f:return list(csv.DictReader(f))
    for p in sorted((root/'results').glob('*.csv')):
        fresh=read(Path(tmp)/p.name)
        assert fresh==read(p),p.name
        print('MATCH',p.name,len(fresh))
    catalogue=read(Path(tmp)/'catalogue.csv')
    hist=Counter(row['mark'] for row in catalogue if row['semantics']=='0')
    assert len(hist)==27
    for m,count in hist.items():
        assert count==2**sum(m[i:i+2]=='**' for i in (0,1))
    assert all(int(r['nested_max'])==int(r['nested_min'])==int(r['k2'])+(r['shape']=='C3')
               for r in catalogue)
    print('All checks passed.')

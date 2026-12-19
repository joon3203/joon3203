from monitor import gate
"""Aggregate local forward runs. Unfinished observations are reported separately."""
from pathlib import Path
from core import stats
from collections import defaultdict
import json,math,sys
groups=defaultdict(dict)
for path in (Path.home()/'ICARUS-21-logs').glob('paper-*.jsonl'):
    for line in path.read_text(encoding='utf8').splitlines():
        try: p=json.loads(line)
        except ValueError: continue
        group='AI' if p['ai'] else p.get('group','primary')
        groups[group][(path.name,p['start'])]=p
if not groups: print('토스 모의 기록 없음 · 합성 시세는 제외')
for name,g in groups.items():
    if name!='control': print(gate(list(g.values())))
    rows=[p for p in g.values() if 'end' in p]
    s=stats(rows)
    print(name,s,'미종료',len(g)-len(rows))
    n=s['n']
    if n:
        p=s['wins']/n
        z=1.96
        a=p+z*z/(2*n)
        b=z*math.sqrt((p*(1-p)+z*z/(4*n))/n)
        print('95% Wilson 구간 (독립 가정, 참고용)',*[round(100*x/(1+z*z/n),2) for x in (a-b,a+b)])

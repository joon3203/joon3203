import json,sys
from pathlib import Path
from collections import defaultdict
def read(path):
 return [json.loads(line) for line in Path(path).read_text(encoding='utf8').splitlines()]
def score(split,pred):
 rows=read(Path(__file__).with_name(split+'.jsonl'))
 answers={r['id']:r['label'] for r in pred}
 if len(answers)!=len(pred) or set(answers)!={r['id'] for r in rows} or not set(answers.values())<={'A','B'}:
  raise ValueError('ID 누락, 중복 또는 잘못된 정답')
 pairs=defaultdict(list)
 for r in rows:
  pairs[r['kind'],r['pair']].append(answers[r['id']]==r['completion'].strip())
 avg=lambda a:sum(a)/len(a)
 return dict(single=avg(sum(pairs.values(),[])),pair=avg([all(v) for v in pairs.values()]),**{k:avg([all(v) for (kind,_),v in pairs.items() if kind==k]) for k in ['same','switch']})
if __name__=='__main__':
 if sys.argv[1]=='check':
  for split in ['dev','test','transfer']:
   rows=read(Path(__file__).with_name(split+'.jsonl'))
   correct=[dict(id=r['id'],label=r['completion'].strip()) for r in rows]
   assert min(score(split,correct).values())==1
   assert score(split,[dict(id=r['id'],label='A') for r in rows])==dict(single=.5,pair=.25,same=.5,switch=0)
  print('Scoring checks passed')
 else:print(score(sys.argv[1],read(sys.argv[2])))

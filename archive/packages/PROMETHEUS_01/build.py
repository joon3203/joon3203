from pathlib import Path
import random,json
from collections import Counter
root=Path(__file__).parent
def save(name,rows):
 (root/name).write_text(''.join(json.dumps(r,ensure_ascii=False)+'\n' for r in rows),encoding='utf8')
specs={'train':(256,['장학금','연구비','도서 대출','실습실 이용']),'dev':(32,['기숙사 입사','강의실 대관']),'test':(64,['교환 학생','동아리 지원']),'transfer':(64,['우주선 탑승','화물 반출'])}
seen=set()
rand=random.Random(114)
codes=iter(rand.sample(range(1000,10000),sum(x[0] for x in specs.values())))
for split,(size,topics) in specs.items():
 pairs=[]
 for i in range(size):
  topic=topics[(i//16)%len(topics)]
  a,b=['등록','승인'] if split!='transfer' else ['검역','인증']
  if i%2:a,b=b,a
  flip=(i//2)%2
  rule='AND' if i%8<4 else 'OR'
  contrast=(i//8)%2
  code=str(next(codes))
  reverse=rand.choice([True,False])
  pair=[]
  for change in (0,1):
   v=[int(rule=='AND')]*2
   v[flip]=change
   if contrast:v[1-flip]=int(rule=='OR')
   y=all(v) if rule=='AND' else any(v)
   if split!='transfer':
    cond='두 항목을 모두' if rule=='AND' else '두 항목 중 하나 이상을'
    facts=[f'{k} {"완료" if z else "미완료"}' for k,z in zip((a,b),v)]
    if reverse:facts.reverse()
    p=f'{topic} 심사 {code}번. 심사 항목은 {a} 및 {b}. {cond} 완료하면 통과하고 그 밖에는 탈락한다. 기록은 {", ".join(facts)}. 통과하면 A, 아니면 B. 정답:'
   else:
    cond='한 항목이라도 빠지면 불가하다' if rule=='AND' else '둘 다 빠진 경우에만 불가하다'
    facts=[f'{k} 표식 {"있음" if z else "없음"}' for k,z in zip((a,b),v)]
    if reverse:facts.reverse()
    p=f'{topic} 규정. {a}·{b} 표식이 모두 있으면 허용된다. {cond}. 다른 조건은 없다. {code}호에는 {", ".join(facts)}. 허용이면 A, 불가면 B. 정답:'
   assert p not in seen
   seen.add(p)
   pair.append(dict(id=code+str(change),pair=code,rule=rule,bits=v,kind='same' if contrast else 'switch',prompt=p,completion=' A' if y else ' B'))
  assert (pair[0]['completion']==pair[1]['completion'])==bool(contrast)
  pairs.append(pair)
 rows=sum(pairs,[])
 assert Counter(x['completion'] for x in rows)=={' A':size,' B':size}
 save(split+'.jsonl',rows)
 print(split,len(rows))
 if split=='train':train=pairs
for seed in [17,41,83]:
 rng=random.Random(seed)
 groups=[]
 for j in range(0,len(train),16):
  ps=train[j:j+16]
  sameA=[p for p in ps[8:] if p[0]['completion']==' A']
  sameB=[p for p in ps[8:] if p[0]['completion']==' B']
  for k in range(4):
   selected=[ps[k],ps[k+4],sameA[k],sameB[k]]
   groups.append([p[:] for p in selected])
 # Reassign within topic only, preserving topic and rule at every step.
 rng.shuffle(groups)
 # Shuffle matched pairs across batches while retaining the label of every slot.
 seq=[sum(g,[]) for g in groups]
 alt=[list(row) for row in seq]
 for j in [1,3,5,7]:
  for topic in specs['train'][1]:
   idx=[i for i,row in enumerate(seq) if row[j]['prompt'].startswith(topic)]
   assert len(idx)==16
   offset=rng.randrange(1,len(idx))
   for n,i in enumerate(idx):alt[i][j]=seq[idx[(n+offset)%len(idx)]][j]
 for i in range(len(seq)):
  order=rng.sample(range(8),8)
  seq[i]=[seq[i][j] for j in order]
  alt[i]=[alt[i][j] for j in order]
  assert len(set(r['pair'] for r in alt[i]))==8
  assert [r['completion'] for r in alt[i]]==[r['completion'] for r in seq[i]]
  assert sum(r['completion']==' A' for r in seq[i])==4
 for name,bs in [('paired',seq),('separate',alt)]:
  flat=sum(bs,[])
  assert Counter(x['id'] for x in flat)==Counter(x['id'] for x in sum(train,[]))
  save(f'{name}_{seed}.jsonl',[dict(step=i+1,ids=[r['id'] for r in row]) for i,row in enumerate(bs)])

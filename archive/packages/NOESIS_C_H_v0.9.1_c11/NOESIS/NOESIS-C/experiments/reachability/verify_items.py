"""실험 문항의 정답을 파이썬과 NOESIS 엔진으로 다시 계산한다. 사용: python3 verify_items.py <noesis.js> [참가자 수]"""
import sys, json, subprocess, pathlib, collections
here=pathlib.Path(__file__).parent; sys.path.insert(0,str(here.parents[1]/'simulations')); from items import dist, closure, cues
X=json.loads(subprocess.run(['node',str(here/'check_items.js'),sys.argv[2] if len(sys.argv)>2 else '20'],capture_output=True,text=True,check=True).stdout)
c=collections.Counter(); docs=[]; idx=[]; pairs=collections.defaultdict(list); struct=collections.defaultdict(set)
for x in X:
    E=[tuple(e) for e in x['E']]
    if x['kind'] in('ask','choose'):
        good={tuple(g) for g in x['good']}; assert dist(E) is None
        for u in range(6):
            for v in range(6):
                if u!=v and (u,v)!=(0,1) and (u,v) not in E: c['질문 채점']+=1; c['질문 채점 불일치']+=((dist(E+[(u,v)]) is not None)!=((u,v) in good))
        c['고르기 정답 하나 아님']+=sum(tuple(o) in good for o in x['options'])!=1; continue
    ans=dist(E,und=x['rep']=='문') is not None; c['문항']+=1; c['정답 불일치']+=ans!=x['ans']
    if x['rep']=='문': c['문 함정']+= x['trap']; c['문 함정 오류']+= x['trap']!=((dist(E) is not None)!=ans); continue
    nm=x['names']; docs.append('\n'.join(f'가정 {nm[u]} → {nm[v]}' for u,v in E)+f'\n가정 {nm[0]}\n판정 {nm[1]}'); idx.append(ans)
    if 'pair' in x:
        k=cues(dict(E=E,pos={i:p for i,p in enumerate(x['P'])})); pairs[(x['p'],x['b'],x['pair'])].append((x['ans'],tuple(k.values())))
R=json.loads(subprocess.run(['node',str(here.parents[2]/'verify/batch.js'),sys.argv[1]],input=json.dumps(docs),capture_output=True,text=True,check=True).stdout)
c['엔진 대조']=len(R); c['엔진 불일치']=sum((r['ok'][0]['verdict']=='필연')!=a for r,a in zip(R,idx))
c['단서 일치 쌍']=len(pairs); c['단서 불일치 쌍']=sum(len(v) not in(2,4) or {a for a,_ in v}!={True,False} or len({k for _,k in v})!=1 for v in pairs.values())
for k,v in c.items(): print(k,v)
assert not any(v for k,v in c.items() if '불일치' in k or '오류' in k or '아님' in k)
print('통과')

"""C의 설계 계산을 다시 실행한다(약 2분). 사람 자료를 만들지 않는다. 사용: python3 run_design.py"""
import random, json, collections, pathlib, numpy as np, pandas as pd
from scipy import stats
from shortcuts import *; from mechanism import *
OUT=pathlib.Path(__file__).parent.parent/'results'; OUT.mkdir(exist_ok=True)
def align(a,b):
    """거짓 문항을 참 문항과 같은 순서·배치로 맞춘다."""
    b['pos']=a['pos']; e=[x for x in b['E'] if x not in a['E']][0]; b['E']=[x if x in b['E'] else e for x in a['E']]; return a,b
# 1. 훈련 세트별로 살아남는 지름길
r=random.Random(20261215); T=[x for _ in range(5000) for x in pair(r)]; accT=(predict(feats(T))==np.array([x['ans'] for x in T])).mean(1); rows=[]
for g,f in {'사슬식 출제':lambda n:[naive(r) for _ in range(n)],'무작위 구조':lambda n:[rand(r) for _ in range(n)],'최소 대조쌍':lambda n:[x for _ in range(n//2) for x in pair(r)]}.items():
    for n in [4,8,12,16,24,32,48,64,96]:
        s=[];best=[];tr=[]
        for _ in range(400):
            X=f(n); a=(predict(feats(X))==np.array([x['ans'] for x in X])).mean(1); s.append((a==1).sum()); tr.append(a.max()); best.append(accT[a==a.max()].mean())
        rows.append(dict(출제=g,문항=n,완전생존_평균=np.mean(s),하나이상생존=np.mean(np.array(s)>0),최고지름길_훈련정확도=np.mean(tr),그지름길_검사정확도=np.mean(best)))
pd.DataFrame(rows).to_csv(OUT/'shortcut_survival.csv',index=False)
# 2. 단서 일치 쌍과 단서 조합표의 상한
r=random.Random(77); k=0; by={2:0,3:0,4:0}
for _ in range(20000):
    a,b=align(*pair(r))
    if cues(a)==cues(b): k+=1; by[a['d']]+=1
def matched():
    while True:
        a,b=align(*pair(r))
        if cues(a)==cues(b): return a,b
Z=[x for _ in range(3000) for x in matched()]; aM=(predict(feats(Z))==np.array([x['ans'] for x in Z])).mean(1)
X=[x for _ in range(60000) for x in pair(r)]; F=feats(X); y=np.array([x['ans'] for x in X])
def table(cols):
    key=F[:,cols]@(1<<np.arange(len(cols))); h=len(y)//2; d=collections.defaultdict(lambda:[0,0])
    for a,b in zip(key[:h],y[:h]): d[a][int(b)]+=1
    return float(np.mean([(d[a][1]>=d[a][0])==b for a,b in zip(key[h:],y[h:])]))
C='출발에서 닿는 곳이 셋 이상'; ok=[i for i,R in enumerate(RULES) if all(t[0]!=C for t in R[0])]; b=max(ok,key=lambda i:accT[i])
json.dump(dict(yield_=k/20000,by_d=by,matched_min=float(aM.min()),matched_max=float(aM.max()),best_pair_rule=float(accT.max()),best_rule=label(RULES[accT.argmax()]),best_noclosure=float(accT[b]),best_noclosure_rule=label(RULES[b]),table_all=table(list(range(len(NAMES)))),table_noclosure=table([i for i,c in enumerate(NAMES) if c!=C])),open(OUT/'cue_matched.json','w'),ensure_ascii=False,indent=1)
# 3. 표상별 탐색량
def scan(E,fig):
    seen={0}; st=[0]; c=0
    while st:
        u=st.pop(); new=[]
        for a,v in ([e for e in E if e[0]==u] if fig else E):
            c+=1
            if a==u:
                if v==1: return c
                if v not in seen: seen.add(v); new.append(v)
        st+=new[::-1]
    return c
rr=[]
for d in [2,3,4]:
    for ans in (0,1):
        Q=[pair(r,d)[ans]['E'] for _ in range(4000)]; rr.append(dict(사슬길이=d,답=['이어짐','끊김'][ans],문장=np.mean([scan(e,0) for e in Q]),그림=np.mean([scan(e,1) for e in Q])))
S=pd.DataFrame(rr); S['비율']=S.문장/S.그림; S.to_csv(OUT/'representation_scan.csv',index=False)
# 4. 기제 판별
rng=np.random.default_rng(20261215); res=[]; con=[]
for slope in [30,60,120,240]:
    for k in [4,8,16,32,64]:
        sims={m:simulate(m,600,k,slope,rng) for m in MODELS}
        for dn,ds in DESIGNS.items():
            c=np.array([np.bincount(classify(*sims[m],ds,rng),minlength=5)/600 for m in MODELS]); res.append(dict(길이당_ms=slope,칸당_시행=k,설계=dn,정답률=c.trace()/5,최저모형=c.diagonal().min()))
            con+=[dict(길이당_ms=slope,칸당_시행=k,설계=dn,실제=a,판정=b,비율=c[i,j]) for i,a in enumerate(MODELS) for j,b in enumerate(MODELS)]
pd.DataFrame(res).to_csv(OUT/'mechanism_recovery.csv',index=False); pd.DataFrame(con).to_csv(OUT/'mechanism_confusion.csv',index=False)
# 5. 길이 무관성을 입증하는 데 필요한 시행 수
rng=np.random.default_rng(5); q=[]
def passes(true,k,bound=40,R=4000):
    n=3*k; d=np.repeat(D,k); s=rng.uniform(.2,.4,(R,1)); y=(1000+true*(d-3))*np.exp(s*rng.standard_normal((R,n))-s**2/2); x=d-d.mean(); b=y@x/(x@x)
    e=y-y.mean(1,keepdims=True)-b[:,None]*x; return np.mean(b+stats.t.ppf(.95,n-2)*np.sqrt((e**2).sum(1)/(n-2)/(x@x))<bound)
for k in [4,16,32,64,128,256,512]: q.append(dict(칸당_시행=k,길이무관_통과=passes(0,k),빠른절차60_통과=passes(60,k),빠른절차30_통과=passes(30,k)))
pd.DataFrame(q).to_csv(OUT/'equivalence_trials.csv',index=False); print('완료',OUT)

"""훈련 세트가 어떤 지름길을 남기는지 계산한다. 사람 자료가 아니라 문항 집합의 성질이다."""
import random, numpy as np, json, sys
from items import *
NAMES,RULES=rules()
def feats(X): 
    C=[cues(x) for x in X]; return np.array([[c[n] for n in NAMES] for c in C],bool)
def predict(F):
    ix={n:i for i,n in enumerate(NAMES)}; L={(n,b):(F[:,ix[n]] if b else ~F[:,ix[n]]) for n in NAMES for b in(True,False)}
    return np.array([L[t[0]] if k=='단일' else (L[t[0]]&L[t[1]] if k=='그리고' else L[t[0]]|L[t[1]]) for t,k in RULES])
def greedy(pool_pairs,k):
    """남은 지름길을 가장 많이 반박하는 대조쌍을 차례로 고른다."""
    X=[x for p in pool_pairs for x in p]; P=predict(feats(X)); y=np.array([x['ans'] for x in X])
    wrong=(P!=y).reshape(len(RULES),-1,2).any(2); alive=np.ones(len(RULES),bool); pick=[]
    for _ in range(k):
        g=wrong[alive].sum(0)
        if g.max()==0: break
        j=int(g.argmax()); pick.append(j); alive&=~wrong[:,j]
    return pick,int(alive.sum())

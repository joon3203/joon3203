"""표상이 본전을 뽑는 조건. 사람 자료가 아니라 들여다본 관계 수로 센 계산이다.
문장으로 바로 풀기: 질문마다 목록을 훑는다.
구조로 옮겨 풀기: 관계마다 번역 비용 tau를 한 번 내고, 이후 질문은 화살표만 따라간다. 표기 학습 비용은 평생 쓰는 문제 수로 나눈다.
단위: 관계 하나를 들여다보는 비용 = 1"""
import random,csv,pathlib,statistics as st
def cost(n,m,r):
    E=set()
    while len(E)<m:
        a,b=r.sample(range(n),2); (b,a) in E or E.add((a,b))
    E=list(E); r.shuffle(E); s,g=r.sample(range(n),2); out=[]
    for fig in(0,1):
        seen={s}; q=[s]; c=0; hit=0
        while q and not hit:
            u=q.pop()
            for a,b in([e for e in E if e[0]==u] if fig else E):
                c+=1
                if a==u:
                    if b==g: hit=1; break
                    if b not in seen: seen.add(b); q.append(b)
        out.append(c)
    return out
r=random.Random(5); R=[]
for m in(3,6,12,24,48):
    n=max(4,round(m*.9)); C=[cost(n,m,r) for _ in range(6000)]; S,G=[st.mean(c[i] for c in C) for i in(0,1)]
    for tau in(1,3,6): R.append(dict(관계수=m,문장_질문당=round(S,1),구조_질문당=round(G,1),번역비용=tau,본전_질문수=round((m+tau*m)/(S-G),2)))
p=pathlib.Path(__file__).resolve().parents[1]/'results/representation_payoff.csv'
with open(p,'w',newline='') as f: w=csv.DictWriter(f,R[0].keys()); w.writeheader(); w.writerows(R)
for x in R: print(x)

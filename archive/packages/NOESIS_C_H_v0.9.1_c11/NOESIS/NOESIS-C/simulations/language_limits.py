"""표상언어의 한계 네 가지를 계산한다. 사람 자료가 아니다. 사용: python3 language_limits.py"""
import itertools, math, random, json, pathlib
out={}
# 1. 기호를 늘리면 얼마나 짧아지나: 세 이름으로 만들 수 있는 256가지 뜻 전부의 최단 길이(이름과 기호 수)
ALL=255; V=[0b10101010,0b11001100,0b11110000]
OP2={'&':lambda a,b:a&b,'|':lambda a,b:a|b,'→':lambda a,b:(~a|b)&ALL,'=':lambda a,b:~(a^b)&ALL,'×':lambda a,b:~(a&b)&ALL}
maj=lambda a,b,c:a&b|a&c|b&c
def shortest(ops):
    L={v:1 for v in V}; by={1:set(V)}; n=1
    while len(L)<256 and n<40:
        n+=1; new=set()
        if '!' in ops: new|={~a&ALL for a in by.get(n-1,())}
        for i in range(1,n-1):
            for a in by.get(i,()):
                for b in by.get(n-1-i,()):
                    for o in ops:
                        if o in OP2: new.add(OP2[o](a,b))
        if '2+' in ops:
            for i in range(1,n-2):
                for j in range(i,n-1-i):
                    k=n-1-i-j
                    if k>=j:
                        for a in by.get(i,()):
                            for b in by.get(j,()):
                                for c in by.get(k,()): new.add(maj(a,b,c))
        new-=L.keys(); by[n]=new; L.update({x:n for x in new})
    return L
rows=[]
for ops in (['×'],['!','&'],['!','&','|'],['!','&','|','→'],['!','&','|','→','='],['!','&','|','→','=','×'],['!','&','|','→','=','×','2+']):
    L=shortest(ops); rows.append(dict(기호=''.join(f' {o}' for o in ops).strip(),기호수=len(ops),평균=round(sum(L.values())/len(L),2),최장=max(L.values()),표현한_뜻=len(L)))
    print(rows[-1])
out['기호와_길이']=rows
# 2. 어떤 언어도 피할 수 없는 하한: 뜻이 2^(2^n)개이므로 기호 k종의 문장은 평균 길이가 이만큼은 된다
def bound(n,k):   # 짧은 문장부터 모두 다른 뜻에 쓴다고 쳐도 필요한 평균 길이
    need=2**(2**n); L=1; used=0; tot=0
    while used<need: c=min(k**L,need-used); tot+=c*L; used+=c; L+=1
    return tot*1000//need/1000
out['평균_길이_하한']=[dict(이름=n,기호_10종=bound(n,10),기호_100종=bound(n,100)) for n in (3,4,6,8,10)]; print(out['평균_길이_하한'])
# 3. 미래의 질문을 모두 지키려 하면: 8개 이름(256경우)에서 무작위 예/아니오 질문 k개에 답할 수 있는 가장 거친 요약
r=random.Random(1); rows=[]
for k in (1,2,4,6,8,10,12,16,24):
    s=sum(len(set(zip(*[[r.random()<.5 for _ in range(256)] for _ in range(k)]))) for _ in range(200))/200; rows.append(dict(지킬_질문=k,남는_묶음=round(s,1),비트=round(math.log2(s),2)))
out['질문을_지키는_값']=rows; print(rows)
# 4. 잘못 옮긴 관계 하나: 구조로 옮긴 뒤에는 틀린 답이 질문마다 되풀이된다
def reach(E,n):
    R=[]
    for s in range(n):
        seen={s}; q=[s]
        for u in q:
            for a,b in E:
                if a==u and b not in seen: seen.add(b); q.append(b)
        R.append(seen)
    return R
rows=[]
for m in (6,12,24):
    n=max(4,round(m*.9)); d=t=0; any_=0
    for _ in range(1500):
        E=set()
        while len(E)<m:
            a,b=r.sample(range(n),2); (b,a) in E or E.add((a,b))
        E=list(E); i=r.randrange(m); F=E[:]; F[i]=F[i][::-1]; A,B=reach(E,n),reach(F,n); x=sum((g in A[s])!=(g in B[s]) for s in range(n) for g in range(n) if s!=g); d+=x; t+=n*(n-1)
    rows.append(dict(관계=m,방향_하나_틀림_때_바뀌는_답=round(d/t,3),오류율5퍼센트면_한곳이상_틀릴_확률=round(1-.95**m,3)))
out['옮김_오류']=rows; print(rows)
# 5. 검증을 몇 번 되풀이할까: 오류 확률 e, 한 번에 잡을 확률 p, 검증 비용 c(오류 손해=1), 같은 눈으로는 못 보는 비율 b
def stop(e,p,c,b):
    k=0; left=e*(1-b)
    while left*p>c: left*=1-p; k+=1
    return k,left+e*b
rows=[dict(못_보는_비율=b,비용=c,되풀이=stop(.3,.6,c,b)[0],남는_오류=round(stop(.3,.6,c,b)[1],3)) for b in (0,.2,.5) for c in (.05,.01,.001)]
out['검증_깊이']=rows; [print(x) for x in rows]
p=pathlib.Path(__file__).resolve().parents[1]/'results/language_limits.json'; p.write_text(json.dumps(out,ensure_ascii=False,indent=1),'utf-8')

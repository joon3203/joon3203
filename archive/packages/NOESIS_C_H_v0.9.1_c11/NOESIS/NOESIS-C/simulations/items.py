"""도달 추론 문항의 생성과 지름길 분석.
문항: '가면 갈 수 있다' 관계 m개를 주고, 출발에서 목표까지 이어지는지 묻는다.
노드 0=출발, 1=목표. 관계 순서와 배치 좌표는 정답과 무관하게 무작위로 정한다.
"""
import random, itertools, math
N, M = 6, 6
def dist(E,s=0,g=1,und=False):
    adj={i:set() for i in range(N)}
    for u,v in E:
        adj[u].add(v)
        if und: adj[v].add(u)
    seen={s:0}; q=[s]
    for x in q:
        for y in sorted(adj[x]):
            if y not in seen: seen[y]=seen[x]+1; q.append(y)
    return seen.get(g)
def closure(E,s=0):
    R={s}
    while True:
        k={v for u,v in E if u in R}-R
        if not k: return R
        R|=k
def valid(E): return len(set(E))==M and (0,1) not in E and (1,0) not in E and all(u!=v and (v,u) not in E for u,v in E)
def chain(d,r):
    mid=r.sample(range(2,N),d-1); p=[0]+mid+[1]; return list(zip(p,p[1:]))
def fill(E,r):
    E=list(E)
    while len(E)<M:
        e=tuple(r.sample(range(N),2))
        if e not in E and (e[1],e[0]) not in E and set(e)!={0,1}: E.append(e)
    return E
def yes(d,r):
    while True:
        E=fill(chain(d,r),r)
        if valid(E) and dist(E)==d: return E
def foil(E,d,r):
    """참인 문항에서 관계 하나만 바꿔 답을 뒤집는다. 뒤집기 또는 도착지 변경."""
    out=[]
    for i,(u,v) in enumerate(E):
        for e,k in [((v,u),'뒤집힘')]+[((u,w),'다른 곳') for w in range(N) if w not in(u,v)]:
            F=E[:i]+[e]+E[i+1:]
            if valid(F) and dist(F) is None: out.append((F,k))
    return r.choice(out) if out else None
def dress(E,ans,d,kind,r):
    E=list(E); r.shuffle(E); a=list(range(N)); r.shuffle(a)
    th=r.random()*2*math.pi
    pos={n:(math.cos(th+2*math.pi*k/N),math.sin(th+2*math.pi*k/N)) for k,n in enumerate(a)}
    return dict(E=E,ans=ans,d=d,kind=kind,pos=pos)
def naive(r):
    """흔한 출제 방식: 참은 앞에서 뒤로 적은 사슬, 거짓은 사슬의 한 관계를 지우고 무관한 관계로 채움."""
    while True:
        d=r.choice([2,3,4]); c=chain(d,r); ans=r.random()<.5
        if not ans: c.pop(r.randrange(len(c)))
        E=fill(c,r)
        if valid(E) and (dist(E) is not None)==ans and (not ans or dist(E)==d): return dict(dress(E,ans,d,'사슬' if ans else '빠짐',r),E=E)
def rand(r):
    """무작위 구조에서 참/거짓만 반반."""
    ans=r.random()<.5
    while True:
        E=fill([],r); d=dist(E)
        if valid(E) and (d is not None)==ans: return dress(E,ans,d or 0,'무작위',r)
def pair(r,d=None):
    """최소 대조쌍: 관계 하나만 다른 참/거짓."""
    while True:
        k=d or r.choice([2,3,4]); E=yes(k,r); f=foil(E,k,r)
        if f: return dress(E,True,k,'사슬',r),dress(f[0],False,k,f[1],r)
def cues(x):
    E=x['E']; o=lambda n:sum(u==n for u,v in E); i=lambda n:sum(v==n for u,v in E)
    s1={v for u,v in E if u==0}; g1={u for u,v in E if v==1}; p=x['pos']
    first=next((k for k,e in enumerate(E) if 0 in e),9); last=next((k for k,e in reversed(list(enumerate(E))) if 1 in e),-1)
    ud=dist(E,und=True)
    return {
     '출발에서 나가는 화살표가 있다':o(0)>0,'출발에서 둘 이상 나간다':o(0)>1,'목표로 들어오는 화살표가 있다':i(1)>0,'목표로 둘 이상 들어온다':i(1)>1,
     '출발로 들어오는 화살표가 없다':i(0)==0,'목표에서 나가는 화살표가 없다':o(1)==0,
     '방향을 무시하면 이어져 있다':ud is not None,'방향을 무시하면 두 칸 이내':ud is not None and ud<=2,
     '두 걸음 안에 닿는다':bool(s1&g1),'출발이 먼저, 목표가 나중에 적혀 있다':first<last,
     '첫 관계가 출발로 시작':E[0][0]==0,'마지막 관계가 목표로 끝남':E[-1][1]==1,
     '거꾸로 가는 길이 있다':dist(E,1,0) is not None,'출발에서 닿는 곳이 셋 이상':len(closure(E))-1>=3,
     '목표가 출발의 오른쪽':p[1][0]>p[0][0],'오른쪽 화살표가 더 많다':sum(p[v][0]>p[u][0] for u,v in E)>M/2,
     '출발과 목표가 가깝다':math.dist(p[0],p[1])<1.2}
def rules():
    """지름길 후보: 단서 하나, 그 부정, 두 단서의 그리고/또는."""
    names=list(cues(yes_item())); lit=[(n,b) for n in names for b in(True,False)]
    R=[((a,),'단일') for a in lit]
    for a,b in itertools.combinations(lit,2):
        if a[0]!=b[0]: R+=[((a,b),'그리고'),((a,b),'또는')]
    return names,R
def yes_item():
    r=random.Random(0); return dress(yes(2,r),True,2,'사슬',r)
def label(rule):
    t=[('' if b else '아님: ')+n for n,b in rule[0]]
    return t[0] if rule[1]=='단일' else f' {rule[1]} '.join(f'({x})' for x in t)

"""NOESIS 연산의 분석형 아키텍처 시뮬레이터. 사이클 정확 모형이 아니다.
작업을 다섯 종류 연산의 순서로 풀고, 구조마다 연산 처리량, 메모리 대역, 시작 비용으로 시간을 계산한다.
 BOOL  2^n비트 열끼리의 논리 연산      MOVE  상태 번호의 비트 반전·교환(열 전체 이동)
 ANY   열이 비었는지 검사              STEP  상태마다 다음 상태의 값 읽기(불규칙 접근)
 GROUP 상태마다 번호 다시 매기기
CPU 값은 이 저장소의 bulk.c 측정에서 얻는다. 나머지 구조의 값은 공개된 등급을 본뜬 가정이며 실제 제품의 성능이 아니다.
"""
import csv, math, pathlib, random
HERE=pathlib.Path(__file__).resolve().parents[1]
B=[{k:float(v) for k,v in r.items()} for r in csv.DictReader(open(HERE/'results/bulk.csv'))]
OPS=16
def interp(col,n):
    P=[(r['n'],math.log(r[col]/2**r['n'])) for r in B if r[col]>0]
    if n<=P[0][0]: return math.exp(P[0][1])
    for (a,x),(b,y) in zip(P,P[1:]):
        if a<=n<=b: return math.exp(x+(y-x)*(n-a)/(b-a))
    return math.exp(P[-1][1])
# 처리량 단위: BOOL은 바이트/ns, STEP·GROUP은 상태/ns, mem은 바이트/ns, start는 ns
ARCH={
 'CPU 1코어(측정)':dict(kind='cpu'),
 'CPU 16코어':dict(kind='cpu16',start=3e3,eff=.8,memscale=6),
 'GPU':dict(kind='dev',start=1.5e4,bool=2e4,mem=1.5e3,step=10,group=3,gran=1,inflate=1),
 'NPU':dict(kind='dev',start=2e4,bool=6e4,mem=1.5e3,step=0,group=0,gran=1,inflate=8),
 '인메모리 비트 연산':dict(kind='pim',start=1e3,bool=3.2e2,mem=25,step=0,group=0,gran=65536,inflate=1),
 '데이터플로(재구성형)':dict(kind='flow',start=1.5e4,config=1e5,bool=8e3,mem=5e2,step=3,group=1,gran=1,inflate=1),
}
def trace(work,n):
    """(연산, 열 수). 식 평가는 논리 연산 16개와 검사 1개. 미래 묶기는 회차마다 STEP과 GROUP."""
    if work=='식 평가': return [('BOOL',OPS),('ANY',1)]
    if work=='미래 묶기': return [('BOOL',OPS)]+[('STEP',1),('GROUP',1)]*8
    raise KeyError(work)
def run(arch,work,n,batch=1,cfg=None):
    """반환: 시간(ns), 논리 연산 바이트, 주 메모리에서 옮긴 바이트"""
    a=cfg or ARCH[arch]; S=2.0**n*batch; col=S/8; T=trace(work,n); ops=mem=0.0; t=a.get('start',0.0)
    nb=sum(k for o,k in T if o in('BOOL','ANY','MOVE')); ns=sum(k for o,k in T if o=='STEP'); ng=sum(k for o,k in T if o=='GROUP')
    ops=nb*col
    cpu_step=interp('gather',n)*S; 
    if a['kind'] in('cpu','cpu16'):
        b=interp('block_simd',n)*S*nb/(OPS+1); s=cpu_step*(ns+2.5*ng)   # GROUP 비용은 STEP의 2.5배로 둠(8변수 측정에서 보정)
        if a['kind']=='cpu16': b/=16*a['eff']; s/=min(16*a['eff'],a['memscale'] if S>2**22 else 1e9)
        t+=b+s; mem=0 if S*9<4e6 else S*5*(ns+ng)
        return t,ops,mem
    col=max(col,a['gran']); t+=a.get('config',0)
    t+=nb*col*a['inflate']/a['bool']
    if a['kind']=='pim': w=n*col; mem+=w; t+=w/a['mem']      # 변수 열을 먼저 메모리에 써야 한다
    if ns:
        if a['step']: t+=S*ns/a['step']+S*ng/a['group']; mem+=S*5*(ns+ng)
        else: t+=col/a['mem']+cpu_step*(ns+2.5*ng); mem+=col+S*5*(ns+ng)   # 지원하지 않는 연산은 CPU로 돌려보낸다
    return t,ops,mem
def crossover(arch,work,base='CPU 1코어(측정)',cfg=None,batch=1,hi=40):
    """base보다 빨라지고 그 뒤로 계속 빠른 최소 n"""
    best=None
    for n in range(hi,7,-1):
        if run(arch,work,n,batch,cfg)[0]<run(base,work,n,batch)[0]: best=n
        else: break
    return best
def shaken(arch,rng,f=4):
    c=dict(ARCH[arch])
    for k in('start','config','bool','mem','step','group'):
        if c.get(k): c[k]*=math.exp(rng.uniform(-math.log(f),math.log(f)))
    return c
# 진리표를 만들지 않는 소프트웨어 대안: 순서 있는 이진 결정 그래프(BDD)의 크기
def bdd(build,n):
    U={}; C={}
    def mk(v,l,h): return l if l==h else U.setdefault((v,l,h),len(U)+2)
    inv={}
    def node(u): return inv[u]
    def ap(op,a,b):
        if op=='&':
            if a==0 or b==0: return 0
            if a==1: return b
            if b==1 or a==b: return a
        else:
            if a==1 or b==1: return 1
            if a==0: return b
            if b==0 or a==b: return a
        k=(op,min(a,b),max(a,b))
        if k in C: return C[k]
        va,la,ha=inv[a]; vb,lb,hb=inv[b]; v=min(va,vb)
        r=mk(v,ap(op,la if va==v else a,lb if vb==v else b),ap(op,ha if va==v else a,hb if vb==v else b))
        if r>1 and r not in inv: inv[r]=(v,)+next((k[1],k[2]) for k in [next(x for x in reversed(U) if U[x]==r)])
        C[k]=r; return r
    def var(i):
        r=mk(i,0,1); inv[r]=(i,0,1); return r
    f=build(var,ap,n); seen=set(); st=[f]
    while st:
        x=st.pop()
        if x>1 and x not in seen: seen.add(x); st+=inv[x][1:]
    return len(seen)
def chain_expr(var,ap,n):
    f=0
    for i in range(n-1): f=ap('|',f,ap('&',var(i),var(i+1)))
    return f
def match_far(var,ap,n):   # 망[a1 b1, a2 b2 ...], 변수 순서 a1..ak b1..bk
    f=0; h=n//2
    for i in range(h): f=ap('|',f,ap('&',var(i),var(i+h)))
    return f
def match_near(var,ap,n):
    f=0
    for i in range(0,n-1,2): f=ap('|',f,ap('&',var(i),var(i+1)))
    return f

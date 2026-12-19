"""학습 기제 판별 가능성 분석. 사람 자료가 아니다. 가정한 규칙대로 반응하는 계산 모형으로 설계만 평가한다.

칸: T 훈련한 문항 그대로 / S 구조는 같고 이름만 새것 / N 구조도 새것. 각 칸에 사슬 길이 d=2,3,4.
모형            길이에 따라 느려지는 칸   단서 일치 거짓 문항
 절차 가속 P     T S N                  맞힘
 사례 인출 I     S N                    맞힘
 구조 청크 C     N                      맞힘
 지름길   H     없음                   절반(참은 맞고 거짓은 틀림)
 일반 직관 A     없음                   맞힘        <- NOESIS가 원하는 상태
반응시간 = (a + b*d) * 로그정규 잡음. 길이와 무관한 칸은 상수.
"""
import numpy as np
D=np.array([2,3,4]); CELLS='TSN'; MODELS='PICHA'; SLOPED=dict(P='TSN',I='SN',C='N',H='',A='')
GRID=np.r_[0.002,np.geomspace(.005,1.5,70)]
def simulate(model,R,k,slope,rng,acc=.95):
    y=np.empty((R,3,3,k)); a=rng.uniform(700,1500,(R,1,1)); s=rng.uniform(.2,.4,(R,1,1,1))
    flat=rng.uniform(700,1500,(R,1,1))
    for c,n in enumerate(CELLS):
        mu=(a[:,0]+slope*D) if n in SLOPED[model] else np.repeat(flat[:,0],3,1)
        y[:,c]=np.log(mu)[:,:,None]
    y+=s*rng.standard_normal(y.shape)
    foil=rng.binomial(3*k,.5 if model=='H' else acc,R)   # 단서 일치 쌍의 정답 수
    return y,foil
def sse_flat(y): return ((y-y.mean((1,2,3),keepdims=True))**2).sum((1,2,3))
def sse_slope(y):
    best=np.full(len(y),np.inf)
    for r in GRID:
        z=y-np.log(1+r*D)[None,None,:,None]; best=np.minimum(best,((z-z.mean((1,2,3),keepdims=True))**2).sum((1,2,3)))
    return best
def classify(y,foil,design,rng,acc=.95):
    R,_,_,k=y.shape; use=[CELLS.index(c) for c in design['cells']]; n=len(use)*3*k; S=np.empty((R,5))
    for j,m in enumerate(MODELS):
        sl=[i for i in use if CELLS[i] in SLOPED[m]]; fl=[i for i in use if i not in sl]; e=0; p=1
        if sl: e=e+sse_slope(y[:,sl]); p+=2
        if fl: e=e+sse_flat(y[:,fl]); p+=1
        S[:,j]=n*np.log(e/n)+p*np.log(n)
        if design['foil']:
            q=.5 if m=='H' else acc; S[:,j]-=2*(foil*np.log(q)+(3*k-foil)*np.log(1-q))
    return (S+1e-6*rng.random(S.shape)).argmin(1)   # 완전히 같은 예측은 무작위로 고른다
DESIGNS={'훈련 문항만':dict(cells='T',foil=False),'훈련+새 구조':dict(cells='TN',foil=False),'훈련+새 이름+새 구조':dict(cells='TSN',foil=False),'세 칸+단서 일치 쌍':dict(cells='TSN',foil=True)}

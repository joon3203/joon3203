"""실험 결과 파일(JSON)을 요약한다. 사용: python3 analyze.py 결과1.json [결과2.json ...]
한 사람 자료로는 그 사람의 상태만 서술한다. 조건 간 효과는 여러 사람을 무작위 배정했을 때만 말할 수 있다.
"""
import sys, json, math, collections, pathlib, statistics as st
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[2]/'simulations'))
import numpy as np
from scipy import stats
from mechanism import CELLS, SLOPED, GRID
NAME=dict(P='빨라진 절차',I='사례 인출',C='구조 청크',H='지름길',A='일반 직관')
BOUND=40   # 사슬이 한 단계 길어질 때 허용할 추가 시간(ms). 잠정값이며 자료 수집 전에 확정해야 한다.
def line(rows):
    d=np.array([x['d'] for x in rows],float); y=np.array([x['rt'] for x in rows],float)
    if len(set(d))<2 or len(d)<6: return None
    r=stats.linregress(d,y); t=stats.t.ppf(.95,len(d)-2); return r.slope,r.slope-t*r.stderr,r.slope+t*r.stderr
def wilson(k,n):
    if not n: return (0,1)
    z=1.96; p=k/n; c=(p+z*z/2/n)/(1+z*z/n); h=z*math.sqrt(p*(1-p)/n+z*z/4/n/n)/(1+z*z/n); return max(0,c-h),min(1,c+h)
def models(rows,hit,n):
    """mechanism.py와 같은 다섯 모형을 시행 수가 다른 칸에서도 비교한다(BIC)."""
    L={c:(np.array([x['d'] for x in rows if x['cell']==c],float),np.log([x['rt'] for x in rows if x['cell']==c])) for c in CELLS}; N=sum(len(v[0]) for v in L.values()); out={}
    if any(len(v[0])<3 for v in L.values()): return None
    g={c:v[1].mean() for c,v in L.items()}   # 저장된 답을 꺼내는 칸은 새로 계산하는 칸보다 빨라야 한다
    for m in NAME:
        e=0;p=1
        sl=[c for c in CELLS if c in SLOPED[m]]; fl=[c for c in CELLS if c not in sl]
        if sl:
            d=np.concatenate([L[c][0] for c in sl]); y=np.concatenate([L[c][1] for c in sl]); e+=min(((z:=y-np.log(1+g*d))-z.mean())@(z-z.mean()) for g in GRID); p+=2
        if fl: y=np.concatenate([L[c][1] for c in fl]); e+=((y-y.mean())**2).sum(); p+=1
        if (m=='I' and g['T']>=min(g['S'],g['N'])) or (m=='C' and (g['T']+g['S'])/2>=g['N']): continue
        q=.5 if m=='H' else .95
        out[m]=N*math.log(max(e,1e-9)/N)+p*math.log(N)-2*(hit*math.log(q)+(n-hit)*math.log(1-q))
    return out
def report(f):
    R=json.load(open(f,encoding='utf-8')); D=[x for x in R['data'] if not x.get('hidden')]; print(f"\n# {R['id']} · 훈련 표현 {R['cond']} · {R['role']} · 마친 회차 {len(R['done'])} · 화면을 벗어난 시행 제외 {len(R['data'])-len(D)}")
    if len(R['done'])>1: print('실제 간격(일):',[round((np.datetime64(t[:19])-np.datetime64(R['done'][0][:19]))/np.timedelta64(1,'D'),1) for t in R['done'][1:]])
    for s in sorted({x['session'] for x in D}):
        print(f'\n## {s+1}회차')
        B=collections.OrderedDict()
        for x in D:
            if x['session']==s: B.setdefault((x['block'],x['cell'] if x['kind'] in('test','transfer') else ''),[]).append(x)
        for (b,c),v in B.items():
            k=sum(x['correct'] for x in v); lo,hi=wilson(k,len(v)); ok=[x['rt'] for x in v if x['correct']]
            print(f"{b} {c}: {k}/{len(v)} (95% {lo:.2f}~{hi:.2f}), 맞힌 문항 중앙값 {st.median(ok)/1000:.1f}초" if ok else f'{b} {c}: 0/{len(v)}', f"· 우연 수준 {np.mean([x['chance'] for x in v]):.2f}" if 'chance' in v[0] else '')
            if 'rt2' in v[0]: print('  다시 볼 때',sum(x['correct2'] for x in v),'/',len(v),'· 첫 응답 없음',sum(x['response'] is None for x in v),'· 사라진 뒤에 답함',sum(x['rt']>x['limit'] for x in v))
        for r in R['ratings']:
            if r['session']==s: print(f"  힘듦 {r['effort']} 기억 부담 {r['memory']} · {r['block']}")
        T=[x for x in D if x['session']==s and x['kind']=='test']; Y=[x for x in T if x['cell'] in CELLS and x['truth'] and x['correct'] and 200<x['rt']<60000]
        pair=[x for x in T if x['cell']=='짝']; n=len(pair)
        if not n: continue
        hit=sum(x['correct'] for x in pair); both=collections.defaultdict(list); [both[x['pair']].append(x['correct']) for x in pair]
        print(f'단서 일치 쌍: 양쪽 모두 맞힌 쌍 {sum(len(v)==2 and all(v) for v in both.values())}/{len(both)}. 단서만 쓰는 고정 규칙은 0쌍.')
        for c in CELLS:
            z=line([x for x in Y if x['cell']==c]); print(f'  {c} 한 단계당', '자료 부족' if not z else f'{z[0]:.0f}ms (90% {z[1]:.0f}~{z[2]:.0f})')
        z=line([x for x in Y if x['cell'] in 'SN']); good=sum(len(v)==2 and all(v) for v in both.values()); p=stats.binom.sf(good-1,len(both),.25); few=min(sum(x['cell']==c and x['d']==d for x in Y) for c in CELLS for d in(2,3,4))
        print(f'  찍어서 이만큼 맞힐 확률 {p:.4f}')
        M=models(Y,hit,n)
        if few<16: print(f'  기제 순위: 칸·길이마다 시행이 {few}개뿐이라 표시하지 않음 (최소 16)')
        elif M: b=sorted(M,key=M.get); print('  모형 순위(참고):',', '.join(f'{NAME[m]} +{M[m]-M[b[0]]:.1f}' for m in b))
        if z and z[2]<BOUND and p<.01: print('  판정: 새 문항에서도 길이와 거의 무관하고 정확하다. 일반 직관 후보.')
        else: print('  판정 보류: 길이 무관성' ,'충족' if z and z[2]<BOUND else '미입증','· 단서 일치 쌍 정확도','충족' if p<.01 else '미입증')
if __name__=='__main__':
    for f in sys.argv[1:]: report(f)

"""한 사람의 그림 문항 시간을 어떤 풀이 과정이 가장 잘 예측하는지 본다. 사용: python3 process_rt.py 결과파일.json
서로 다른 문항을 통째로 빼고 예측한다(같은 문항이 반복되므로). 탐색적 분석이며 확증이 아니다."""
import sys,json,subprocess,itertools,math,pathlib,numpy as np,pandas as pd
H=pathlib.Path(__file__).resolve().parent
EXP=H
def load(F):
    R=json.load(open(F)); J=R['data']
    js="const c=require('./core.js');const p=c.plan(%s,%s).sessions[0];process.stdout.write(JSON.stringify(p.blocks.flatMap(b=>b.items.map(x=>x.P))))"%(json.dumps(R['id']),json.dumps(R['cond']))
    return J,json.loads(subprocess.run(['node','-e',js],capture_output=True,text=True,cwd=EXP,check=True).stdout)
def search(E,s,g,P):
    """가지 순서를 무작위로 한 깊이 우선 탐색 200회의 평균. 따라간 화살표 수와 화면 길이"""
    rng=np.random.default_rng(0); n=[];L=[]
    for _ in range(200):
        used=set(); seen={s}; st=[s]; k=l=0; hit=False
        while st and not hit:
            u=st[-1]; nx=[v for a,v in E if a==u and (u,v) not in used]
            if not nx: st.pop(); continue
            v=nx[rng.integers(len(nx))]; used.add((u,v)); k+=1; l+=math.dist(P[u],P[v])
            if v==g: hit=True
            elif v not in seen: seen.add(v); st.append(v)
        n.append(k); L.append(l)
    return np.mean(n),np.mean(L)
def side(a,b,c): return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def cross(a,b,c,d): return side(a,b,c)*side(a,b,d)<-1e-9 and side(c,d,a)*side(c,d,b)<-1e-9
def frame(F):
    R=[]
    for x,p in zip(*load(F)):
        if x['kind'] not in('pre','train','test') or x['rep']!='그림' or not x['correct']: continue
        E=[tuple(e) for e in x['E']]; f=search(E,0,1,p); b=search([(v,u) for u,v in E],1,0,p)
        R.append(dict(item=x['names'],y=math.log(x['rt']),s=x['rt']/1000,truth=x['truth'],d=x['d'] if x['truth'] else 0,fwd=f[0],fwdL=f[1],bwd=b[0],bwdL=b[1],both=min(f[0],b[0]),start_out=sum(u==0 for u,v in E),goal_in=sum(v==1 for u,v in E),cross=sum(cross(p[a],p[b_],p[c],p[d]) for (a,b_),(c,d) in itertools.combinations(E,2)),test=x['kind']=='test',pre=x['kind']=='pre'))
    return pd.DataFrame(R)
def sse(c,D):
    X=np.c_[np.ones(len(D)),D.test,D.pre,*(D[k] for k in c)].astype(float); e=np.zeros(len(D))
    for it in D.item.unique():
        t=(D.item==it).values; e[t]=D.y[t]-X[t]@np.linalg.lstsq(X[~t],D.y[~t],rcond=None)[0]
    return (e**2).sum()
def table(D,reps=1000):
    b0=sse([],D); rng=np.random.default_rng(1); out=[]
    for nm,c in [('모든 문항이 같은 시간',[]),('정답 종류',['truth']),('앞에서 따라간 화살표',['fwd']),('앞에서 따라간 길이',['fwdL']),('뒤에서 따라간 화살표',['bwd']),('뒤에서 따라간 길이',['bwdL']),('앞뒤 중 짧은 쪽',['both']),('출발 화살표 수',['start_out']),('목표 화살표 수',['goal_in']),('선 교차',['cross']),('정답 종류+앞',['truth','fwd']),('정답 종류+뒤',['truth','bwd'])]:
        r=1-sse(c,D)/b0; p=np.nan
        if c:
            it=D.drop_duplicates('item').set_index('item')[c]; n=0
            for _ in range(reps):
                q=it.copy(); q.index=rng.permutation(it.index); G=D.copy(); G[c]=q.loc[D.item].values; n+=1-sse(c,G)/b0>=r
            p=(n+1)/(reps+1)
        X=np.c_[np.ones(len(D)),D.test,D.pre,*(D[k] for k in c)].astype(float); out.append(dict(설명=nm,예측개선=round(r,3),뒤섞기p=p,계수=np.round(np.linalg.lstsq(X,D.y,rcond=None)[0][3:],3).tolist()))
    return pd.DataFrame(out)
if __name__=='__main__':
    D=frame(sys.argv[1]); print(len(D),'시행, 서로 다른 문항',D.item.nunique()); print(table(D).to_string())
    print('시간(초) 최소/하위 10%/중앙',D.s.min(),round(D.s.quantile(.1),1),round(D.s.median(),1))
    Y=D[D.truth==1]; print('이어지는 문항, 길이별 중앙값',Y.groupby('d').s.median().round(1).to_dict(),Y.groupby('d').size().to_dict())
    t=Y[Y.test]; print('검사 단계만',t.groupby('d').s.median().round(1).to_dict()); print('안 이어지는 문항 중앙값',round(D[D.truth==0].s.median(),1))

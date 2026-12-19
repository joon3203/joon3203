"""첫 시범과 같은 문항에서, 정말로 화살표를 하나씩 따라가는 사람이라면 그 흔적이 잡혔을까. 사용: python3 power_rt.py 결과.json"""
import sys,pathlib,numpy as np; from scipy import stats
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/'experiments/reachability')); from process_rt import frame
D=frame(sys.argv[1]); rng=np.random.default_rng(3); g=D.groupby('item'); n=g.size(); f=g.fwd.first()
X=np.c_[np.ones(len(D)),D.test,D.pre].astype(float); D['r']=D.y-X@np.linalg.lstsq(X,D.y,rcond=None)[0]; m=g.r.mean() if 'r' in g.obj else D.groupby('item').r.mean()
print('관측: 문항 평균과 따라간 화살표의 순위상관 %.2f, p=%.2f'%stats.spearmanr(f,m)); v=D.r.var(); w=D.groupby('item').r.var().mean(); b=max(0,m.var()-w*(1/n).mean()); print('잡음 SD(로그) 시행 %.2f, 문항 %.2f, 한 문항당 화살표 %.1f~%.1f'%(w**.5,b**.5,f.min(),f.max()))
base=np.exp(D.y).median()
for step in(0,100,200,400,800):
    h=0
    for _ in range(3000):
        t=np.log(np.maximum(1500,base-step*f.median()+step*f))+rng.normal(0,b**.5,len(f))+rng.normal(0,1,len(f))*(w/n)**.5; s=stats.linregress(f,t); h+=s.slope>0 and s.pvalue<.10
    print(f'화살표당 {step}ms라면 이 자료에서 발견할 확률 {h/3000:.2f}')

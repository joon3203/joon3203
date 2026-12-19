import time, re
import numpy as np
import pandas as pd
import requests
from sklearn.linear_model import LogisticRegression
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import brier_score_loss, log_loss, roc_auc_score
from threadpoolctl import threadpool_limits

BASE='https://openapi.tossinvest.com'
FEATURES=['mom1','mom5','mom10','vwap_gap','rvol','volatility','zscore','rsi','atr_pct','trend','minute']
class Toss:
    def __init__(self, client_id, secret):
        self.id=client_id; self.secret=secret; self.token=None; self.expiry=0; self.http=requests.Session()
    def auth(self):
        if self.token and time.monotonic()<self.expiry: return
        r=self.http.post(BASE+'/oauth2/token',data={'grant_type':'client_credentials','client_id':self.id,'client_secret':self.secret},timeout=20)
        if not r.ok: raise RuntimeError(f'토큰 발급 HTTP {r.status_code}: 자격증명·허용 IP·호출 한도 확인')
        j=r.json(); self.token=j['access_token']; self.expiry=time.monotonic()+max(0,int(j.get('expires_in',3600))-60)
    def get(self,path,params=None,account=None):
        if path not in {'candles','prices','orderbook','accounts','holdings','transactions'}: raise ValueError('읽기 전용 허용 목록 밖의 요청')
        self.auth(); headers={'Authorization':'Bearer '+self.token}
        if account is not None: headers['X-Tossinvest-Account']=str(account)
        for _ in range(3):
            r=self.http.get(BASE+'/api/v1/'+path,params=params,headers=headers,timeout=20)
            if r.status_code!=429: break
            try: delay=float(r.headers.get('Retry-After',2))
            except ValueError: delay=2
            time.sleep(min(10,max(1,delay)))
        if not r.ok: raise RuntimeError(f'{path}: HTTP {r.status_code} (권한·종목·호출 한도 확인)')
        return r.json()['result']
    def candles(self,symbol,pages=60,progress=None):
        if not re.fullmatch(r'[A-Z0-9.\-]+',symbol): raise ValueError('티커 형식 오류')
        rows=[]; cursor=None; seen=set()
        for i in range(pages):
            q={'symbol':symbol,'interval':'1m','count':200,'adjusted':'true'}
            if cursor: q['before']=cursor
            j=self.get('candles',q); rows.extend(j['candles']); cursor=j.get('nextBefore')
            if progress: progress((i+1)/pages)
            if not cursor or cursor in seen or not j['candles']: break
            seen.add(cursor); time.sleep(.25)
        return normalize(pd.DataFrame(rows).rename(columns={'openPrice':'open','highPrice':'high','lowPrice':'low','closePrice':'close'}))

def normalize(df):
    required=['timestamp','open','high','low','close','volume']
    if not set(required)<=set(df): raise ValueError('OHLCV 데이터가 없거나 필드가 부족합니다.')
    d=df[required].copy(); d['timestamp']=pd.to_datetime(d.timestamp,utc=True,errors='coerce')
    for c in required[1:]: d[c]=pd.to_numeric(d[c],errors='coerce')
    d=d.replace([np.inf,-np.inf],np.nan).dropna().sort_values('timestamp').drop_duplicates('timestamp',keep='last')
    d=d[(d[['open','high','low','close']]>0).all(axis=1)&(d.volume>=0)&(d.high>=d[['open','close','low']].max(axis=1))&(d.low<=d[['open','close','high']].min(axis=1))]
    return d[d.timestamp+pd.Timedelta(minutes=1)<=pd.Timestamp.now(tz='UTC')].reset_index(drop=True)

def features(raw):
    d=normalize(raw); local=d.timestamp.dt.tz_convert('America/New_York'); mins=local.dt.hour*60+local.dt.minute
    d=d[(local.dt.weekday<5)&(mins>=570)&(mins<960)].copy(); local=d.timestamp.dt.tz_convert('America/New_York')
    d['day']=local.dt.strftime('%Y-%m-%d'); d['minute']=local.dt.hour*60+local.dt.minute-570
    d['segment']=(d.timestamp.diff()!=pd.Timedelta(minutes=1)).cumsum()
    g=d.groupby('segment',sort=False); day=d.groupby('day',sort=False)
    for n in (1,5,10): d[f'mom{n}']=g.close.pct_change(n,fill_method=None)
    typical=(d.high+d.low+d.close)/3; d['pv']=typical*d.volume
    d['vwap']=d.groupby('day').pv.cumsum()/day.volume.cumsum().replace(0,np.nan)
    # A session starting late or having missing bars does not have a full-session VWAP.
    full=(day.cumcount()==d.minute); d.loc[~full,'vwap']=np.nan
    d['vwap_gap']=d.close/d.vwap-1
    # Same clock-minute volume, prior observed sessions only; exclude current observation.
    d['rvol']=d.volume/d.groupby('minute').volume.transform(lambda s:s.shift().rolling(20,min_periods=3).mean()).replace(0,np.nan)
    d['volatility']=d.groupby('segment').mom1.transform(lambda s:s.rolling(20).std())
    mean=g.close.transform(lambda s:s.rolling(20).mean()); sd=g.close.transform(lambda s:s.rolling(20).std())
    d['zscore']=(d.close-mean)/sd.replace(0,np.nan)
    delta=g.close.diff(); d['gain']=delta.clip(lower=0); d['loss']=-delta.clip(upper=0)
    ag=d.groupby('segment').gain.transform(lambda s:s.rolling(14).mean()); al=d.groupby('segment').loss.transform(lambda s:s.rolling(14).mean())
    d['rsi']=100*ag/(ag+al).replace(0,np.nan); d.loc[(ag==0)&(al==0),'rsi']=50
    prev=g.close.shift(); d['tr']=pd.concat([d.high-d.low,(d.high-prev).abs(),(d.low-prev).abs()],axis=1).max(axis=1)
    d['atr']=d.groupby('segment').tr.transform(lambda s:s.rolling(14).mean()); d['atr_pct']=d.atr/d.close
    d['trend']=g.close.transform(lambda s:s.rolling(5).mean())/mean-1
    d['support']=g.low.transform(lambda s:s.shift().rolling(20).min()); d['resistance']=g.high.transform(lambda s:s.shift().rolling(20).max())
    return d.replace([np.inf,-np.inf],np.nan).reset_index(drop=True)

def outcome_labels(d,h,tp,sl,cost):
    # Decision after t close; entry at t+1 open. Stop first on ambiguous same bar.
    o,hi,lo,cl=[d[k].to_numpy() for k in ['open','high','low','close']]; seg=d.segment.to_numpy(); n=len(d)
    y=np.full(n,np.nan); ret=y.copy()
    for i in range(n-h):
        if seg[i]!=seg[i+h]: continue
        entry=o[i+1]; upper=entry*(1+tp); lower=entry*(1-sl); exit=cl[i+h]; success=0
        for j in range(i+1,i+h+1):
            if o[j]<=lower: exit=o[j]; break
            if o[j]>=upper: exit=upper; success=1; break
            if lo[j]<=lower: exit=lower; break
            if hi[j]>=upper: exit=upper; success=1; break
        y[i]=success; ret[i]=exit/entry-1-cost
    return d.assign(y=y,net_return=ret)

def calibrate(model,x,y):
    p=np.clip(model.predict_proba(x)[:,1],1e-6,1-1e-6); z=np.log(p/(1-p)).reshape(-1,1)
    return LogisticRegression().fit(z,y)
def predict(model,cal,x):
    p=np.clip(model.predict_proba(x)[:,1],1e-6,1-1e-6)
    return cal.predict_proba(np.log(p/(1-p)).reshape(-1,1))[:,1]

def analyze_model(d,h,tp,sl,cost):
    a=outcome_labels(d,h,tp,sl,cost).dropna(subset=FEATURES+['y','net_return']); days=sorted(a.day.unique()); result={'n':len(a),'days':len(days),'prob':None,'ev':None}
    if len(days)<16 or len(a)<1600: return dict(result,reason='최소 16개 유효 거래일 및 1,600개 학습 표본 필요 (RVOL 준비 기간 별도)')
    # Disjoint days prevent label overlap at split boundaries. Within each test day use spaced observations.
    n=len(days); cuts=[int(n*.5),int(n*.65),int(n*.8)]; blocks=np.split(np.array(days),cuts)
    parts=[a[a.day.isin(b)] for b in blocks]; tr,ca,va,te=parts
    te=te[te.minute%(h+1)==0].copy(); va=va[va.minute%(h+1)==0].copy()
    if any(len(s)<50 or s.y.value_counts().min()<10 or s.y.nunique()<2 for s in [tr,ca,va,te]): return dict(result,reason='분할별 성공/실패 표본 부족')
    base=float(tr.y.mean()); models=[('Logistic regression',make_pipeline(StandardScaler(),LogisticRegression(max_iter=500))),('Histogram gradient boosting',HistGradientBoostingClassifier(max_iter=100,max_leaf_nodes=15,min_samples_leaf=40,l2_regularization=2,random_state=42))]
    scores=[]; fitted=[]
    with threadpool_limits(limits=2):
        for name,m in models:
            m.fit(tr[FEATURES],tr.y); c=calibrate(m,ca[FEATURES],ca.y); pv=predict(m,c,va[FEATURES]); score=brier_score_loss(va.y,pv); scores.append({'model':name,'validation_brier':score}); fitted.append((score,name,m,c))
        _,name,m,c=min(fitted,key=lambda z:z[0]); pt=predict(m,c,te[FEATURES]); latest=d.tail(1)
        brier=brier_score_loss(te.y,pt); baseline=brier_score_loss(te.y,np.full(len(te),base)); result.update(model=name,scores=scores,test_brier=brier,baseline_brier=baseline,auc=roc_auc_score(te.y,pt),logloss=log_loss(te.y,pt),test_n=len(te),base=base)
        if brier>=baseline or result['auc']<=.5: return dict(result,reason='독립 테스트에서 기준 확률보다 충분한 우위를 확인하지 못함')
        if latest[FEATURES].isna().any(axis=None): return dict(result,reason='최근 분봉의 입력 지표 부족')
        if int(latest.minute.iloc[0])+h>=390: return dict(result,reason='정규장 마감까지 예측 기간 부족')
        p=float(predict(m,c,latest[FEATURES])[0])
    bucket=min(9,int(p*10)); mask=np.minimum(9,(pt*10).astype(int))==bucket; sub=te.loc[mask]
    if len(sub)<40: return dict(result,reason='유사 예측확률 구간의 독립 테스트 표본 40개 미만',bucket_n=len(sub))
    observed=float(sub.y.mean()); # Wilson interval: descriptive only; dependence between days remains.
    nsub=len(sub); z=1.96; den=1+z*z/nsub; center=(observed+z*z/(2*nsub))/den; half=z*np.sqrt(observed*(1-observed)/nsub+z*z/(4*nsub*nsub))/den
    result.update(prob=p,ev=float(sub.net_return.mean()),bucket_n=nsub,observed=observed,interval=(center-half,center+half),reason='독립 테스트 기준 통과; 실전 우위가 입증된 것은 아님')
    return result

def book_stats(book):
    bids=sorted([(float(x['price']),float(x['volume'])) for x in book['bids'] if float(x['price'])>0 and float(x['volume'])>0],reverse=True)
    asks=sorted([(float(x['price']),float(x['volume'])) for x in book['asks'] if float(x['price'])>0 and float(x['volume'])>0]); k=min(5,len(bids),len(asks))
    if not k or asks[0][0]<bids[0][0]: raise ValueError('유효한 양방향 호가 없음')
    bid,ask=bids[0][0],asks[0][0]; b=sum(x[1] for x in bids[:k]); a=sum(x[1] for x in asks[:k])
    return {'bid':bid,'ask':ask,'spread':(ask-bid)/((ask+bid)/2),'imbalance':(b-a)/(b+a),'levels':k,'timestamp':book.get('timestamp'),'currency':book.get('currency')}

def journal_stats(df):
    # Each row is a completed round trip; same currency, net P&L; no deposits/withdrawals.
    d=df.copy(); d['exit_time']=pd.to_datetime(d.exit_time,utc=True,errors='raise'); d=d.sort_values('exit_time'); p=pd.to_numeric(d.net_pnl,errors='raise');
    if len(p)==0 or not np.isfinite(p).all(): raise ValueError('유효 거래가 없습니다.')
    win=p[p>0]; loss=p[p<0]; return {'n':len(p),'win_rate':len(win)/len(p),'expectancy':p.mean(),'profit_factor':win.sum()/(-loss.sum()) if len(loss) else None,'payoff':win.mean()/(-loss.mean()) if len(win) and len(loss) else None,'net_pnl':p.sum()}

def equity_stats(df):
    d=df.copy(); d['date']=pd.to_datetime(d.date,errors='raise'); d=d.sort_values('date'); e=pd.to_numeric(d.equity,errors='raise');
    if d.date.duplicated().any() or len(e)<2 or not np.isfinite(e).all() or (e<=0).any(): raise ValueError('중복 없는 일별 양의 평가액 필요')
    r=e.pct_change().dropna(); return {'mdd':float((1-e/e.cummax()).max()),'sharpe':float(np.sqrt(252)*r.mean()/r.std()) if len(r)>1 and r.std()>0 else None}

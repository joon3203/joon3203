import urllib.request,json,time,concurrent.futures,pathlib
import pandas as pd,numpy as np
P=pathlib.Path(__file__).resolve().parent;P.mkdir(exist_ok=True)
probe=json.load(open(P/'ena_probe.json'))
end=max(x['timestamp'] for x in probe['chart']);start=end-30*86400000

def get(t):
 u=f'https://api.coinone.co.kr/public/v2/chart/KRW/ENA?interval=5m&size=500&timestamp={t}'
 for i in range(3):
  try:
   x=json.load(urllib.request.urlopen(u,timeout=30));assert x['result']=='success';return x
  except Exception:
   if i==2:raise
if (P/'raw.json').exists():
 pages=json.loads((P/'raw.json').read_text())
else:
 with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex:
  pages=list(ex.map(get,[end-i*499*300000 for i in range(18)]))
(P/'raw.json').write_text(json.dumps(pages))
d=pd.DataFrame([r for p in pages for r in p['chart']]).drop_duplicates('timestamp').sort_values('timestamp')
d=d[(d.timestamp>=start)&(d.timestamp<end)].reset_index(drop=True)
for c in d.columns:d[c]=pd.to_numeric(d[c])
d['kst']=pd.to_datetime(d.timestamp,unit='ms',utc=True).dt.tz_convert('Asia/Seoul')
print('QUALITY',len(d),str(d.kst.iloc[0]),str(d.kst.iloc[-1]),'gaps',int((d.timestamp.diff().dropna()!=300000).sum()),'zero',int((d.quote_volume==0).sum()),flush=True)
c=d.close;v=d.quote_volume
d['ema20']=c.ewm(span=20,adjust=False).mean();d['ema60']=c.ewm(span=60,adjust=False).mean()
priorhigh=d.high.shift().rolling(12).max();volbase=v.shift().rolling(20).mean()
signals={
'breakout':(c>priorhigh)&(v>2*volbase),
'pullback':(d.ema20>d.ema60)&(c.shift()<d.ema20.shift())&(c>d.ema20)&(c>d.open),
'rebound':(c.shift()/c.shift(4)-1<-.01)&(c>d.open)&(c>c.shift())&(v>volbase)
}
# pre-specified holding 30min, entry next open, exit open 6 bars after entry; no intrabar stop ambiguity
split=start+20*86400000
rows=[];trades=[]
for name,s in signals.items():
 for label,lo,hi in [('train20d',start,split),('test10d',split,end)]:
  last_exit=-1;ret=[]
  for i in np.flatnonzero(s.fillna(False).to_numpy()):
   en=i+1;out=en+6
   if i<60 or out>=len(d) or en<=last_exit:continue
   if not (lo<=d.timestamp.iloc[i]<hi and d.timestamp.iloc[out]<hi):continue
   if not np.all(np.diff(d.timestamp.iloc[i:out+1])==300000):continue
   r=d.open.iloc[out]/d.open.iloc[en]-1;ret.append(r);last_exit=out
   trades.append(dict(strategy=name,partition=label,signal=str(d.kst.iloc[i]),entry=str(d.kst.iloc[en]),exit=str(d.kst.iloc[out]),gross=r))
  a=np.array(ret)
  for cost in [0,.002,.006]:
   net=(1+a)*(1-cost)-1;eq=np.r_[1,np.cumprod(1+net)]
   rows.append(dict(strategy=name,partition=label,roundtrip_cost_pct=cost*100,n=len(a),mean_pct=float(net.mean()*100) if len(a) else None,median_pct=float(np.median(net)*100) if len(a) else None,win_pct=float((net>0).mean()*100) if len(a) else None,compound_pct=float((eq[-1]-1)*100),closed_trade_drawdown_pct=float((eq/np.maximum.accumulate(eq)-1).min()*100)))
d.to_csv(P/'candles.csv',index=False);pd.DataFrame(trades).to_csv(P/'trades.csv',index=False)
result={'bars':len(d),'start':str(d.kst.iloc[0]),'end':str(d.kst.iloc[-1]),'gaps':int((d.timestamp.diff().dropna()!=300000).sum()),'zero_volume_pct':float((v==0).mean()*100),'median_5m_range_pct':float(((d.high-d.low)/d.open*100).median()),'median_abs_30m_return_pct':float((c.pct_change(6).abs()*100).median()),'buyhold_pct':float((c.iloc[-1]/d.open.iloc[0]-1)*100),'results':rows}
(P/'results.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2),flush=True)

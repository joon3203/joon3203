import os, math
import numpy as np
import pandas as pd
import plotly.graph_objects as go
from plotly.subplots import make_subplots
import streamlit as st
from engine import Toss,features,analyze_model,book_stats,journal_stats,equity_stats,FEATURES
st.set_page_config(page_title='TYRVEL | Quant Terminal',layout='wide')
st.title('TYRVEL / Quant Terminal')
st.caption('READ ONLY · US regular session · Research / paper trading · v0.1')
st.warning('실거래 주문 기능 없음. 모델 확률은 과거 데이터 기반 추정이며 수익을 보장하지 않습니다. 정규장 분봉만 분석합니다.')
with st.sidebar:
    st.header('Data connection')
    mode=st.radio('Source',['Toss Open API','OHLCV CSV'])
    if mode=='Toss Open API':
        cid=st.text_input('Client ID',value=os.environ.get('TOSS_CLIENT_ID',''),type='password'); secret=st.text_input('Client secret',value=os.environ.get('TOSS_CLIENT_SECRET',''),type='password')
        if st.button('Connect / 연결'):
            try:
                t=Toss(cid,secret); t.auth(); st.session_state.toss=t; st.session_state.pop('raw',None); st.success('인증 성공')
            except Exception as e: st.error(str(e))
        if st.button('Disconnect / 연결 해제'):
            for k in ['toss','raw','book','model','symbol','source'] : st.session_state.pop(k,None)
        symbol=st.text_input('US ticker','AAPL').strip().upper(); pages=st.slider('History pages (200 bars/page)',10,150,80,10)
    else:
        symbol=st.text_input('CSV ticker','CSV').strip().upper(); uploaded=st.file_uploader('timestamp,open,high,low,close,volume (UTC or explicit offset)',type='csv')
    st.header('Trade hypothesis')
    horizon=st.selectbox('Horizon / 분',[5,10,15,30],index=1)
    tp=st.number_input('Take profit %',.1,20.,2.,.1)/100; sl=st.number_input('Stop loss %',.1,20.,1.,.1)/100
    cost=st.number_input('Round-trip cost % / 수수료+슬리피지 가정',0.,5.,.2,.05)/100
    run=st.button('Load & analyze / 분석 실행',type='primary',use_container_width=True)
    update=st.button('Refresh order book / 호가 갱신') if mode=='Toss Open API' else False
    st.caption('시세는 수동 조회. 단타에 필요한 초저지연 스트리밍은 미구현.')
if run:
    for k in ['raw','book','model','symbol','source']: st.session_state.pop(k,None)
    try:
        if mode=='Toss Open API':
            if 'toss' not in st.session_state: raise ValueError('먼저 연결하세요.')
            progress=st.progress(0.,text='과거 1분봉 조회 중'); raw=st.session_state.toss.candles(symbol,pages,lambda x:progress.progress(x)); progress.empty()
            try: st.session_state.book=book_stats(st.session_state.toss.get('orderbook',{'symbol':symbol}))
            except Exception as e: st.warning(f'호가 조회 실패: {e}')
        else:
            if uploaded is None: raise ValueError('CSV를 선택하세요.')
            raw=pd.read_csv(uploaded)
        d=features(raw)
        if d.empty: raise ValueError('미국 정규장 1분봉이 없습니다.')
        with st.spinner('시간순 모델 학습 및 검증 중'): result=analyze_model(d,horizon,tp,sl,cost)
        st.session_state.update(raw=d,model=result,symbol=symbol,source=mode,params=(horizon,tp,sl,cost))
    except Exception as e: st.error(str(e))
if update:
    try:
        if st.session_state.get('source')!=mode or st.session_state.get('symbol')!=symbol: raise ValueError('현재 티커를 먼저 분석하세요.')
        st.session_state.book=book_stats(st.session_state.toss.get('orderbook',{'symbol':symbol}))
    except Exception as e: st.session_state.pop('book',None); st.error(str(e))
market,portfolio,journal=st.tabs(['Market intelligence / 종목 분석','Portfolio / 보유 종목','Journal / 매매 성과'])
def fmt(v,scale=1,suffix='',digits=2):
    try: return f'{float(v)*scale:,.{digits}f}{suffix}' if np.isfinite(float(v)) else 'N/A'
    except (TypeError,ValueError): return 'N/A'
with market:
    if 'raw' not in st.session_state: st.info('왼쪽에서 API 연결 또는 CSV를 선택하고 분석을 실행하세요.')
    else:
        d=st.session_state.raw; r=st.session_state.model; x=d.iloc[-1]; h,t,s,c=st.session_state.params
        st.subheader(st.session_state.symbol+' · 1-minute intelligence')
        age=(pd.Timestamp.now(tz='UTC')-x.timestamp).total_seconds()/60
        st.caption(f"Source: {st.session_state.source} | Last bar: {x.timestamp.tz_convert('America/New_York')} ET | {len(d):,} bars · {d.day.nunique()} sessions | age {age:.1f} min")
        stale=age>3 or age<0 or st.session_state.source=='OHLCV CSV'
        if stale: st.warning('최신 실시간 정규장 데이터가 아닙니다. 과거 연구용으로만 표시합니다.')
        if (h,t,s,c)!=(horizon,tp,sl,cost) or symbol!=st.session_state.symbol or mode!=st.session_state.source: st.warning('입력 조건이 변경되었습니다. 아래는 이전 분석 결과이며 다시 분석해야 적용됩니다.')
        cs=st.columns(4); cs[0].metric('Last completed close',fmt(x.close)); cs[1].metric('VWAP (approx.)',fmt(x.vwap)); cs[2].metric('RVOL',fmt(x.rvol,suffix='×')); cs[3].metric('5m momentum',fmt(x.mom5,100,'%'))
        day=d[d.day==x.day].tail(180); fig=make_subplots(rows=2,cols=1,shared_xaxes=True,row_heights=[.75,.25],vertical_spacing=.04)
        fig.add_trace(go.Candlestick(x=day.timestamp.dt.tz_convert('America/New_York'),open=day.open,high=day.high,low=day.low,close=day.close,name='OHLC'),row=1,col=1)
        fig.add_trace(go.Scatter(x=day.timestamp.dt.tz_convert('America/New_York'),y=day.vwap,name='VWAP',line=dict(color='#e7b55b')),row=1,col=1)
        fig.add_trace(go.Bar(x=day.timestamp.dt.tz_convert('America/New_York'),y=day.volume,name='Volume'),row=2,col=1); fig.update_layout(height=500,xaxis_rangeslider_visible=False,template='plotly_dark',margin=dict(l=10,r=10,t=15,b=10)); st.plotly_chart(fig,use_container_width=True)
        trend='N/A' if not np.isfinite(x.trend) else ('Uptrend' if x.trend>.002 else 'Downtrend' if x.trend<-.002 else 'Range / weak trend')
        rows=[('1m momentum',fmt(x.mom1,100,'%')),('10m momentum',fmt(x.mom10,100,'%')),('VWAP gap',fmt(x.vwap_gap,100,'%')),('Realized volatility (20m, 1m returns)',fmt(x.volatility,100,'%')),('Z-score (20 bars)',fmt(x.zscore)),('RSI (14, SMA)',fmt(x.rsi)),('ATR (14, SMA)',fmt(x.atr)),('ATR %',fmt(x.atr_pct,100,'%')),('Support (previous 20 bars)',fmt(x.support)),('Resistance (previous 20 bars)',fmt(x.resistance)),('Market regime (MA heuristic)',trend)]
        b=st.session_state.get('book');
        if b: rows += [('Best bid',fmt(b['bid'])),('Best ask',fmt(b['ask'])),('Spread',fmt(b['spread'],100,'%')),('Order imbalance',fmt(b['imbalance'])),('Book levels per side',str(b['levels'])),('Quote timestamp',str(b['timestamp']))]
        else: rows += [('Spread','N/A'),('Order imbalance','N/A')]
        rows += [('Historical spread / news sentiment','Not available / not model features'),('Actual slippage / liquidity at execution','Not measured')]
        st.dataframe(pd.DataFrame(rows,columns=['Indicator','Value']),hide_index=True,use_container_width=True)
        st.subheader('Probability lab / 성공확률 연구')
        st.write(f'다음 분봉 시가 진입 가정 · {h}분 내 +{t*100:.2f}% 익절 먼저 / -{s*100:.2f}% 손절 · 왕복 비용 {c*100:.2f}% · 동시 충족 시 손절 우선')
        cs=st.columns(3); cs[0].metric('Target-first probability (model)',fmt(r.get('prob'),100,'%')); cs[1].metric('Historical conditional net return',fmt(r.get('ev'),100,'%')); cs[2].metric('Independent test samples',r.get('test_n','N/A'))
        st.info(r['reason']); st.caption(f"Labeled observations: {r['n']} · sessions: {r['days']} · 선정 모델: {r.get('model','N/A')}")
        if 'scores' in r:
            st.dataframe(pd.DataFrame(r['scores']),hide_index=True); st.write({'test Brier (lower is better)':round(r['test_brier'],5),'baseline Brier':round(r['baseline_brier'],5),'ROC AUC':round(r['auc'],4),'test log loss':round(r['logloss'],5),'train event rate':round(r['base'],4)})
        if r.get('prob') is not None:
            st.write(f"동일 예측확률 10% 구간: {r['bucket_n']}건, 실제 목표 도달 비율 {r['observed']:.1%}. 기술적 Wilson 범위 {r['interval'][0]:.1%}–{r['interval'][1]:.1%} (독립 표본 가정, 시계열 의존성 미반영).")
        st.caption('기대수익은 동일 확률 구간의 독립 테스트 표본 평균이며 거래비용 가정 차감 후 값. 확률은 목표가 선도달 확률이지 순이익 확률이 아닙니다. 과거 호가·뉴스는 학습에 포함하지 않습니다.')
        st.subheader('Position sizing / 위험 예산')
        cs=st.columns(3); equity=cs[0].number_input('Account equity USD',0.,10000000.,1000.,50.); risk=cs[1].number_input('Risk per trade %',.1,5.,.5,.1)/100; entry=cs[2].number_input('Hypothetical entry USD',.0001,1000000.,float(x.close),format='%.4f')
        per=entry*(s+c); q=max(0,math.floor(min(equity/entry,equity*risk/per))); st.write(f'가정 수량 **{q} shares** | 위험 예산 ${equity*risk:,.2f} | 계획 손실(비용 포함) ${q*per:,.2f} | 현금 투입 ${q*entry:,.2f}'); st.caption('갭·거래정지·실제 체결에 따라 손실은 더 커질 수 있습니다. 수량은 계산 예시입니다.')
with portfolio:
    st.subheader('Read-only holdings / 실제 보유 종목')
    if 'toss' not in st.session_state: st.info('토스 API를 연결하면 조회할 수 있습니다.')
    elif st.button('Read holdings / 보유 종목 조회'):
        try:
            api=st.session_state.toss; accounts=api.get('accounts');
            for i,acc in enumerate(accounts,1):
                st.write(f'Account {i} · {acc.get("accountType","")}'); overview=api.get('holdings',account=acc['accountSeq']); items=[]
                for item in overview.get('items',[]):
                    items.append({'symbol':item.get('symbol'),'name':item.get('name'),'currency':item.get('currency'),'quantity':item.get('quantity'),'avg entry':item.get('averagePurchasePrice'),'last':item.get('lastPrice'),'net P&L':item.get('profitLoss',{}).get('amountAfterCost'),'net return %':fmt(item.get('profitLoss',{}).get('rateAfterCost'),100,'%')})
                st.dataframe(pd.DataFrame(items),hide_index=True,use_container_width=True); st.write('보유 종목 평가 손익 (현금 제외)',overview.get('profitLoss',{}))
            if not accounts: st.info('조회 가능한 계좌 없음')
        except Exception as e: st.error(str(e))
    st.caption('계좌 번호는 표시하지 않음. 자동 주문/체결 내역 기반 실현손익 매칭은 미구현.')
with journal:
    st.subheader('Performance / 매매 성과')
    st.write('완료된 왕복 거래별 순손익 CSV (동일 통화, 수수료 포함)와 현금흐름 조정 일별 자산 CSV를 입력하세요.')
    st.download_button('Trade journal CSV template','exit_time,net_pnl\n','journal_template.csv','text/csv'); j=st.file_uploader('Completed round trips',type='csv',key='j')
    if j:
        try:
            stats=journal_stats(pd.read_csv(j)); st.dataframe(pd.DataFrame([stats]),hide_index=True); st.caption('승률/손익비/PF/거래당 기대손익. 통화는 입력 기준.')
        except Exception as e: st.error(str(e))
    st.download_button('Equity CSV template','date,equity\n','equity_template.csv','text/csv'); e=st.file_uploader('Daily flow-adjusted equity',type='csv',key='e')
    if e:
        try:
            stats=equity_stats(pd.read_csv(e)); st.metric('MDD',fmt(stats['mdd'],100,'%')); st.metric('Annualized Sharpe (rf=0)',fmt(stats['sharpe'])); st.caption('정규 거래일별 자산, 현금흐름 조정 전제. 표본이 짧으면 신뢰도가 낮음.')
        except Exception as ex: st.error(str(ex))
    st.caption('파산 확률은 거래별 위험 및 손익의 의존성 가정 없이는 신뢰성 있게 산출할 수 없어 v0.1에서는 생략.')

#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Coinone Quant Lab V3: public API only, backtest & PAPER trading; NEVER real orders.
Python 3.9+ standard library. Run with --help. Not investment advice.
"""
from __future__ import annotations
import argparse
import csv
import datetime as dt
import json
import math
import random
import statistics
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

BASE = 'https://api.coinone.co.kr'
HERE = Path(__file__).resolve().parent
OUT = HERE / 'results'
UTC = dt.timezone.utc
KST = dt.timezone(dt.timedelta(hours=9))
START_KRW = 30_000.0
MIN_KRW = 5_000.0
MARKETS = ('SOL', 'BTC', 'ETH', 'XRP')
INTERVALS = {'1m': 60, '3m': 180, '5m': 300, '15m': 900}


def request_json(path, params=None, attempts=3):
    url = BASE + path + ('?' + urllib.parse.urlencode(params) if params else '')
    for attempt in range(attempts):
        try:
            req = urllib.request.Request(url, headers={'Accept':'application/json',
                'User-Agent':'CoinoneQuantV3-PAPER-only/1.0'})
            with urllib.request.urlopen(req, timeout=10) as r:
                data = json.load(r)
            if not isinstance(data, dict) or data.get('result') != 'success':
                raise RuntimeError('코인원 API 오류: ' + str(data)[:220])
            return data
        except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError, ValueError) as e:
            if attempt == attempts-1:
                raise RuntimeError(f'공개 API 연결 실패: {e}') from e
            time.sleep(1.0 * (2**attempt))
    raise RuntimeError('API unavailable')


def parse_chart_item(x):
    t = dt.datetime.fromtimestamp(int(x['timestamp'])/1000, tz=UTC)
    bar = {'time':t, 'open':float(x['open']), 'high':float(x['high']),
           'low':float(x['low']), 'close':float(x['close']),
           'volume':float(x['quote_volume'])}
    if (not all(math.isfinite(bar[k]) for k in ('open','high','low','close','volume'))
        or min(bar[k] for k in ('open','high','low','close')) <= 0
        or bar['low'] > min(bar['open'],bar['close'])
        or bar['high'] < max(bar['open'],bar['close'])):
        raise RuntimeError('캔들 시세 형식 오류')
    return bar


def fetch_candles(symbol='SOL', bars=1000, interval='1m'):
    """Fetch up to 500 candles/page (Coinone) using historical timestamp pagination.
    Exclude unfinished most-recent candle, keep chronological order, dedupe timestamps.
    """
    symbol = symbol.upper()
    if interval not in INTERVALS:
        raise ValueError('지원 분봉: 1m/3m/5m/15m')
    wanted = bars + 2
    cache = {}
    until = None
    for _ in range(math.ceil(wanted/500)+3):
        params = {'interval':interval, 'size': min(500, max(2,wanted-len(cache)))}
        if until is not None:
            params['timestamp'] = until
        data = request_json(f'/public/v2/chart/KRW/{symbol}',params)
        rows = data.get('chart') or []
        if not rows: break
        old_size = len(cache)
        for x in rows:
            item = parse_chart_item(x)
            cache[item['time']] = item
        # Cursor on last candle timestamp; subtract 1 ms to avoid inclusive duplicates.
        oldest = min(int(x['timestamp']) for x in rows)
        until = oldest - 1
        if len(cache) == old_size or len(cache) >= wanted: break
        time.sleep(0.08)
    now = dt.datetime.now(UTC)
    step = dt.timedelta(seconds=INTERVALS[interval])
    data = [c for c in cache.values() if c['time']+step <= now]
    data.sort(key=lambda b:b['time'])
    if len(data) < 35: raise RuntimeError(f'완료된 분봉 부족: {len(data)}개')
    return data[-bars:]


def fetch_ticker(symbol='SOL'):
    res = request_json(f'/public/v2/ticker_new/KRW/{symbol.upper()}')
    ts = res.get('tickers') or []
    if not ts: raise RuntimeError('티커 값이 비어 있습니다')
    x = ts[0]
    last = float(x['last'])
    best_asks = x.get('best_asks') or []
    best_bids = x.get('best_bids') or []
    # Never silently hallucinate tradable prices if order-book is absent.
    ask = float(best_asks[0]['price']) if best_asks else None
    bid = float(best_bids[0]['price']) if best_bids else None
    stamp = int(x.get('timestamp') or res.get('server_time') or 0)
    if last <= 0 or (ask is not None and bid is not None and (ask < bid or bid<=0)):
        raise RuntimeError('티커 호가 오류')
    if not stamp or abs(dt.datetime.now(UTC).timestamp()*1000-stamp) > 300_000:
        raise RuntimeError('5분 이상 오래된 티커입니다')
    return {'last':last,'ask':ask,'bid':bid,'volume24h':float(x.get('quote_volume',0)),
            'time':dt.datetime.fromtimestamp(stamp/1000,UTC)}


def ema(vals, n):
    a=2/(n+1)
    result=[]
    z=None
    for v in vals:
        z = v if z is None else z*(1-a)+v*a
        result.append(z)
    return result


def rsi(vals, n=14):
    out=[None]*len(vals)
    if len(vals)<=n:return out
    up=sum(max(vals[i]-vals[i-1],0) for i in range(1,n+1))/n
    down=sum(max(vals[i-1]-vals[i],0) for i in range(1,n+1))/n
    for i in range(n,len(vals)):
        if i>n:
            up=(up*(n-1)+max(vals[i]-vals[i-1],0))/n
            down=(down*(n-1)+max(vals[i-1]-vals[i],0))/n
        out[i]=100 if down==0 else 100-100/(1+up/down)
    return out


def signals(bars, strategy='active'):
    if strategy not in ('active','breakout'):
        raise ValueError('active/breakout 만 지원')
    closes=[x['close'] for x in bars]
    ef=ema(closes,5 if strategy=='active' else 7)
    es=ema(closes,13 if strategy=='active' else 21)
    rr=rsi(closes)
    ans=[]
    for i,b in enumerate(bars):
        if i<30:
            ans.append({'buy':False,'reasons':['워밍업: 30개 봉 필요'],'rsi':rr[i]})
            continue
        priorvol=sum(x['volume'] for x in bars[i-20:i])/20
        if strategy=='active':
            checks={
                '단기 추세':ef[i]>=es[i]*0.997,
                '양봉 반등':closes[i]>closes[i-1],
                'RSI 40~73':40<=rr[i]<=73,
                '거래대금 >= 직전 평균 60%':b['volume']>=priorvol*0.6,
            }
        else:
            checks={
                '8봉 고점 돌파': closes[i]>max(x['high'] for x in bars[i-8:i]),
                'EMA7 > EMA21':ef[i]>es[i],
                'RSI 48~78':48<=rr[i]<=78,
                '거래대금 >= 직전 평균 90%':b['volume']>=priorvol*0.9,
            }
        ans.append({'buy':all(checks.values()),
                    'reasons':[k for k,v in checks.items() if not v],
                    'rsi':rr[i],'checks':checks})
    return ans


def entry_budget(cash, equity, stop, risk=0.01, exposure=0.65):
    # Maximum notional limited by both position exposure and max loss at stop.
    budget = min(cash*exposure, equity*risk/max(stop,1e-8))
    return budget if budget>=MIN_KRW else 0


def settings(args):
    if not (0 <= args.fee_bps <= 100 and 0 <= args.slip_bps <= 100):
        raise ValueError('fee-bps/slip-bps는 0~100 범위')
    return {'fee':args.fee_bps/10000, 'slip':args.slip_bps/10000,
            'stop':args.stop_pct/100, 'take':args.take_pct/100,
            'risk':args.risk_pct/100, 'exposure':args.exposure_pct/100,
            'hold':args.hold, 'cooldown':args.cooldown}


def backtest(bars, symbol='SOL', strategy='active', cfg=None, capital=START_KRW):
    """Closed-bar signal -> next bar open fill. Within bar stop prioritized if both touched.
    Market fills approximated by +/-slippage; this is NOT tick-level execution.
    """
    cfg = cfg or {'fee':0.0025,'slip':0.0005,'stop':0.012,
                  'take':0.024,'risk':0.01,'exposure':0.65,'hold':25,'cooldown':3}
    if len(bars)<35: raise ValueError('최소 35봉 필요')
    sig=signals(bars,strategy)
    cash=capital
    position=None
    trades=[]
    curve=[]
    maxeq=capital
    dd=0
    blocked=False
    last_exit_idx=-10000
    for i,b in enumerate(bars):
        if (position is None and not blocked and i>0 and
            i-last_exit_idx > cfg['cooldown'] and sig[i-1]['buy'] and
            i<len(bars)-1):
            budget=entry_budget(cash,cash,cfg['stop'],cfg['risk'],cfg['exposure'])
            if budget:
                buy=b['open']*(1+cfg['slip'])
                qty=budget/(buy*(1+cfg['fee']))
                spent=qty*buy*(1+cfg['fee'])
                cash-=spent
                position={'qty':qty,'entry':buy,'cost':spent,'time':b['time'],'i':i}
        if position is not None:
            p=position
            stop=p['entry']*(1-cfg['stop'])
            take=p['entry']*(1+cfg['take'])
            exit_price=None;reason=None
            if b['open']<=stop:exit_price=b['open'];reason='GAP_STOP'
            elif b['open']>=take:exit_price=b['open'];reason='GAP_TAKE'
            elif b['low']<=stop:exit_price=stop;reason='STOP'
            elif b['high']>=take:exit_price=take;reason='TAKE'
            elif (b['time']-p['time']).total_seconds()/60>=cfg['hold']:
                exit_price=b['close'];reason='TIME'
            elif i==len(bars)-1:
                exit_price=b['close'];reason='END'
            if exit_price is not None:
                sell=exit_price*(1-cfg['slip'])
                gain=p['qty']*sell*(1-cfg['fee'])
                pnl=gain-p['cost']
                cash+=gain
                trades.append({'symbol':symbol,'strategy':strategy,
                    'entry':iso(p['time']),'exit':iso(b['time']),
                    'buy':round(p['entry'],7),'sell':round(sell,7),
                    'pnl':round(pnl,3),'pnl_pct':round(100*pnl/p['cost'],3),'reason':reason})
                position=None
                last_exit_idx=i
        equity=cash+(position['qty']*b['close']*(1-cfg['fee']-cfg['slip']) if position else 0)
        maxeq=max(maxeq,equity)
        dd=max(dd,(maxeq-equity)/maxeq if maxeq else 0)
        if equity<=capital*0.90:blocked=True
        curve.append((iso(b['time']),round(equity,3)))
    # Force close on the final candle to report realized equity consistently.
    if position is not None:
        p=position
        sell=bars[-1]['close']*(1-cfg['slip'])
        gain=p['qty']*sell*(1-cfg['fee'])
        pnl=gain-p['cost']
        cash+=gain
        trades.append({'symbol':symbol,'strategy':strategy,'entry':iso(p['time']),
                       'exit':iso(bars[-1]['time']),'buy':round(p['entry'],7),
                       'sell':round(sell,7),'pnl':round(pnl,3),
                       'pnl_pct':round(100*pnl/p['cost'],3),'reason':'END'})
        curve[-1]=(curve[-1][0],round(cash,3))
    n=len(trades)
    wr=sum(x['pnl']>0 for x in trades)/n*100 if n else 0
    avg=statistics.mean(x['pnl'] for x in trades) if n else 0
    return {'symbol':symbol,'strategy':strategy,'initial':capital,'final':cash,
        'pnl':cash-capital, 'return_pct':100*(cash/capital-1),
        'buyhold_pct':100*(bars[-1]['close']/bars[0]['open']-1),
        'count':n,'win_rate':wr,'avg_pnl':avg,'max_dd_pct':100*dd,
        'from':iso(bars[0]['time']),'to':iso(bars[-1]['time']),
        'trades':trades,'curve':curve,'blocked':blocked}


def iso(t):
    return t.astimezone(KST).strftime('%Y-%m-%d %H:%M KST')


def export(result, tag):
    OUT.mkdir(exist_ok=True)
    base=OUT/tag
    csvp=base.with_suffix('.csv')
    with csvp.open('w',newline='',encoding='utf-8-sig') as f:
        cols=['symbol','strategy','entry','exit','buy','sell','pnl','pnl_pct','reason']
        w=csv.DictWriter(f,fieldnames=cols);w.writeheader();w.writerows(result['trades'])
    jsonp=base.with_suffix('.json')
    reduced={k:v for k,v in result.items() if k!='curve'}
    jsonp.write_text(json.dumps(reduced,ensure_ascii=False,indent=2),encoding='utf-8')
    return csvp,jsonp


def print_result(r, tag=None):
    print(f'{r["symbol"]:>4} {r["strategy"]:<8} 거래={r["count"]:>3}회 | '
          f'{r["initial"]:,.0f} -> {r["final"]:,.0f}원 | 순수익={r["return_pct"]:+.2f}% | '
          f'승률={r["win_rate"]:4.1f}% | 기대손익(표본평균)={r["avg_pnl"]:+.1f}원/거래 | '
          f'최대낙폭={r["max_dd_pct"]:.2f}% | 보유수익={r["buyhold_pct"]:+.2f}%')
    if tag:
        a,b=export(r,tag)
        print('  저장:',a,'/',b)


def inspect(candles,strategy):
    x=signals(candles,strategy)[-1]
    print('최종 완료봉:',iso(candles[-1]['time']))
    print('종가:',candles[-1]['close'],'| RSI:',round(x['rsi'],1) if x['rsi'] is not None else '-')
    print('매수 신호:', 'YES (다음 봉에서만)' if x['buy'] else 'NO')
    for label,value in x.get('checks',{}).items():print('  ', 'PASS' if value else 'FAIL',label)
    return x


def split_test(bars,symbol,cfg,split=0.7):
    # Indicators are warmed up on the full chronological series, but fills only in each segment.
    # Train/test intentionally use standalone segments; no parameter fitting in program.
    cut=int(len(bars)*split)
    if cut<40 or len(bars)-cut<40:raise ValueError('검증 구간별 최소 40봉 필요')
    print('== 과거 70% / 미래 30% 시점 분할 ==')
    for strat in ('active','breakout'):
        for label,data in (('train',bars[:cut]),('test',bars[cut:])):
            r=backtest(data,symbol,strat,cfg)
            print(f'[{label}]',end=' '); print_result(r, f'{symbol}_{strat}_{label}')
    print('주의: 과거/미래는 데이터 분할 기준. 실시간 미래 수익을 예측한 게 아닙니다.')


def synthetic(n=1200):
    rand=random.Random(20261026)
    t=dt.datetime(2026,10,24,tzinfo=UTC)
    price=135000.0
    out=[]
    for i in range(n):
        op=price
        move=rand.gauss(0,0.002)+ (0.004 if i%80==35 else 0)
        close=op*(1+move)
        wiggle=op*abs(rand.gauss(0,0.0008))
        out.append({'time':t+dt.timedelta(minutes=i),'open':op,'close':close,
                    'high':max(op,close)+wiggle,'low':min(op,close)-wiggle,
                    'volume':max(1,rand.gauss(1e8,2e7))})
        price=close
    return out


def save_state(path,state):
    path.parent.mkdir(exist_ok=True)
    tmp=path.with_suffix('.tmp')
    tmp.write_text(json.dumps(state,ensure_ascii=False,indent=2),encoding='utf-8')
    tmp.replace(path)


def paper(symbol,strategy,cfg,poll=15,reset=False,loops=None):
    """Forward only, no private API, never sends real orders.
    Uses current ticker best ask / best bid when available, not candles for entry.
    Safety: no buying on stale candle or missing orderbook; no catch-up simulated fills.
    """
    OUT.mkdir(exist_ok=True)
    path=OUT/f'paper_{symbol}_{strategy}.json'
    if reset and path.exists():
        backup=OUT/f'paper_{symbol}_{strategy}_{int(time.time())}.bak.json'
        path.replace(backup)
        print('이전 모의계좌 백업:',backup)
    if path.exists():
        state=json.loads(path.read_text(encoding='utf-8'))
        if state['symbol']!=symbol or state['strategy']!=strategy:
            raise RuntimeError('저장 계좌 종목/전략 불일치')
        if state.get('cfg')!=cfg:
            raise RuntimeError('비용·손절 설정이 이전과 다릅니다. 동일 설정으로 실행하거나 --reset 지정')
    else:
        candles=fetch_candles(symbol,120)
        state={'symbol':symbol,'strategy':strategy,'cfg':cfg, 'cash':START_KRW,
            'qty':0.0,'entry_px':None,'entry_spent':0.0,'entry_time':None,
            'last_candle':candles[-1]['time'].isoformat(),
            'started':dt.datetime.now(UTC).isoformat(), 'trades':[], 'last_exit':None,
            'last_signal':'새 완료봉을 기다리는 중','halted':False}
        save_state(path,state)
    print(f'코인원 {symbol}/KRW 실시간 모의매매 | {strategy} | {poll}초 간격')
    print('절대 실제 주문하지 않음 · Ctrl+C 종료 · 상태 저장:',path)
    iteration=0
    try:
        while loops is None or iteration<loops:
            iteration+=1
            try:
                quote=fetch_ticker(symbol)
                candles=fetch_candles(symbol,120)
                latest=candles[-1]
                now=dt.datetime.now(UTC)
                if (now-latest['time']).total_seconds()>INTERVALS['1m']*8:
                    raise RuntimeError('최신 완료봉이 너무 오래됨. 매매 스킵')
                bid,ask=quote['bid'],quote['ask']
                if not bid or not ask:
                    raise RuntimeError('호가 없음. 거래 불가: 매매 스킵')
                mark=bid*(1-cfg['slip'])
                eq=state['cash']+state['qty']*mark*(1-cfg['fee'])
                if eq <= START_KRW*0.9:
                    state['halted']=True
                if state['qty']:
                    age=(now-dt.datetime.fromisoformat(state['entry_time'])).total_seconds()/60
                    stop=state['entry_px']*(1-cfg['stop'])
                    take=state['entry_px']*(1+cfg['take'])
                    reason=('STOP' if bid<=stop else 'TAKE' if bid>=take else
                            'TIME' if age>=cfg['hold'] else None)
                    if reason:
                        gain=state['qty']*mark*(1-cfg['fee'])
                        pnl=gain-state['entry_spent']
                        state['cash']+=gain
                        state['trades'].append({'exit':iso(now), 'reason':reason,'pnl':round(pnl,2)})
                        state['qty']=0.0
                        state['entry_px']=None
                        state['entry_spent']=0.0
                        state['entry_time']=None
                        state['last_exit']=now.isoformat()
                        print(f'  PAPER SELL {reason} 손익 {pnl:+.2f}원')
                candle_id=latest['time'].isoformat()
                if candle_id!=state['last_candle']:
                    state['last_candle']=candle_id
                    x=signals(candles,strategy)[-1]
                    state['last_signal']='신호 OK' if x['buy'] else ', '.join(x['reasons'])
                    # No look-ahead: signal only from finished candle after it is observed.
                    # Avoid immediate re-entry following a stop/target.
                    cooldown_ok=(not state['last_exit'] or
                        (now-dt.datetime.fromisoformat(state['last_exit'])).total_seconds()>=cfg['cooldown']*60)
                    if x['buy'] and not state['qty'] and cooldown_ok and not state['halted']:
                        entry=ask*(1+cfg['slip'])
                        budget=entry_budget(state['cash'], state['cash'],cfg['stop'],cfg['risk'],cfg['exposure'])
                        if budget>=MIN_KRW:
                            qty=budget/(entry*(1+cfg['fee']))
                            spent=qty*entry*(1+cfg['fee'])
                            state['cash']-=spent
                            state['qty']=qty
                            state['entry_px']=entry
                            state['entry_spent']=spent
                            state['entry_time']=now.isoformat()
                            print(f'  PAPER BUY {symbol} 매수가={entry:,.2f}원 가상지출={spent:,.2f}원')
                eq=state['cash']+state['qty']*mark*(1-cfg['fee'])
                state['last_equity']=eq
                state['last_quote']={k:(v.isoformat() if isinstance(v,dt.datetime) else v) for k,v in quote.items()}
                state['last_seen']=now.isoformat()
                save_state(path,state)
                pos='보유중' if state['qty'] else '현금(대기)'
                print(f'[{now.astimezone(KST):%H:%M:%S}] {symbol} {quote["last"]:,.2f}원 | '
                      f'가상자산 {eq:,.2f}원 ({eq-START_KRW:+,.2f}) | {pos} | '
                      f'{"손실 중단" if state["halted"] else state["last_signal"]}',flush=True)
            except (RuntimeError,urllib.error.URLError,KeyError,ValueError) as e:
                print('[시세 조회 오류; 이번 회차 건너뜀]',e,file=sys.stderr,flush=True)
            if loops is None or iteration<loops:time.sleep(poll)
    except KeyboardInterrupt:
        print('\n정상 종료:',path)


def parser_args(argv=None):
    p=argparse.ArgumentParser(description='코인원 공개 API 퀀트: 백테스트 + 실시간 모의투자 (실주문 없음)')
    p.add_argument('mode',choices=['demo','inspect','backtest','compare','scan','paper'])
    p.add_argument('--symbol',choices=MARKETS,default='SOL')
    p.add_argument('--bars',type=int,default=1200)
    p.add_argument('--strategy',choices=['active','breakout'],default='active')
    p.add_argument('--fee-bps',type=float,default=25,help='거래당 수수료 bp. 기본 25bp=0.25%%')
    p.add_argument('--slip-bps',type=float,default=5,help='시장충격/호가 미끄러짐, 편도 5bp=0.05%%')
    p.add_argument('--stop-pct',type=float,default=1.2)
    p.add_argument('--take-pct',type=float,default=2.4)
    p.add_argument('--risk-pct',type=float,default=1.0)
    p.add_argument('--exposure-pct',type=float,default=65)
    p.add_argument('--hold',type=int,default=25,help='최대 보유 분')
    p.add_argument('--cooldown',type=int,default=3,help='재진입 금지 분')
    p.add_argument('--poll',type=int,default=15,help='현재가 조회 간격(초)')
    p.add_argument('--reset',action='store_true',help='기존 모의계좌 백업 후 3만원부터 다시')
    a=p.parse_args(argv)
    if not 100<=a.bars<=10000:p.error('--bars는 100~10000')
    if not (0.1<=a.stop_pct<=25 and 0.1<=a.take_pct<=50):p.error('손절/익절 범위 오류')
    if not (0.1<=a.risk_pct<=5 and 10<=a.exposure_pct<=100):p.error('위험/투입 비중 오류')
    if a.hold<1 or a.cooldown<0 or a.poll<10:p.error('hold>=1, cooldown>=0, poll>=10')
    return a


def main(argv=None):
    a=parser_args(argv)
    cfg=settings(a)
    print(f'코인원 PAPER ONLY · 실제 주문 없음 | 설정 거래 수수료 {cfg["fee"]*100:.3f}%/편도, 슬리피지 {cfg["slip"]*100:.3f}%/편도')
    if a.mode=='demo':
        print('!!! 합성 시세 데이터. 실거래 코인원 성과가 아닙니다 !!!')
        print_result(backtest(synthetic(),a.symbol,a.strategy,cfg), 'synthetic_demo')
    elif a.mode=='inspect':
        inspect(fetch_candles(a.symbol,100),a.strategy)
    elif a.mode=='backtest':
        print_result(backtest(fetch_candles(a.symbol,a.bars),a.symbol,a.strategy,cfg),
                     f'{a.symbol}_{a.strategy}_backtest')
    elif a.mode=='compare':
        split_test(fetch_candles(a.symbol,a.bars),a.symbol,cfg)
    elif a.mode=='scan':
        for symbol in MARKETS:
            try:
                result=backtest(fetch_candles(symbol,a.bars),symbol,a.strategy,cfg)
                print_result(result,f'{symbol}_{a.strategy}_backtest')
            except RuntimeError as e: print(symbol,'데이터 오류:',e,file=sys.stderr)
    elif a.mode=='paper':
        paper(a.symbol,a.strategy,cfg,a.poll,a.reset)

if __name__=='__main__':
    try:main()
    except (RuntimeError,ValueError,KeyError,TypeError) as e:
        print('[오류]',e,file=sys.stderr)
        sys.exit(1)

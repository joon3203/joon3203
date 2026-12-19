#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Coinone Pump Lab V4 — PUBLIC DATA, SIGNALS & PAPER RESEARCH ONLY.

Uses only GET /public/v2 endpoints. NO credentials, NO real orders.
Supports event reconstruction with historic candles, a market-wide scanner,
watching new completed candles, and an offline CSV demonstration.
Python 3.9+ standard library only.
"""
from __future__ import annotations

import argparse
import csv
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
import json
import math
from pathlib import Path
import statistics
import sys
import time
from urllib.parse import urlencode
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

BASE = "https://api.coinone.co.kr/public/v2"
KST = timezone(timedelta(hours=9))
UTC = timezone.utc
MINUTE = timedelta(minutes=1)
OUTPUT = Path(__file__).resolve().parent / "results"
# Verified official Coinone announcement published 2026-10-16 08:00 KST:
# https://coinone.co.kr/info/notice/5860
# Static block is a snapshot; consult current official notices for fresh additions.
DELISTING_NOTICE_AT = datetime(2026, 10, 16, 8, tzinfo=KST)
DELISTING_RISK = set("DATA2 EGG FIS HIFI MONPRO FANC DELABS SAROS XPASS LISA SPA GXA".split())
MIN_ORDER_KRW = 5000


@dataclass(frozen=True)
class Bar:
    t: datetime                 # start of one-minute candle, UTC
    o: float
    h: float
    l: float
    c: float
    vol: float                  # quote-volume: KRW traded that minute


@dataclass(frozen=True)
class Signal:
    t: datetime                 # emitted only on completed candle
    symbol: str
    close: float
    rise_5m_pct: float
    volume_ratio: float
    turnover_5m: float
    day_rise_pct: float | None


def fmt_time(t: datetime) -> str:
    return t.astimezone(KST).strftime('%Y-%m-%d %H:%M KST')


def parse_local_time(s: str) -> datetime:
    s = s.replace('T', ' ')
    if len(s) == 10:
        s += ' 23:59'
    return datetime.strptime(s, '%Y-%m-%d %H:%M').replace(tzinfo=KST).astimezone(UTC)


def request_json(path: str, params=None, attempts=3):
    url = BASE + path + ('?' + urlencode(params) if params else '')
    for n in range(attempts):
        try:
            req = Request(url, headers={'Accept': 'application/json', 'User-Agent': 'CoinonePumpLabV4-paper-only/1.0'})
            with urlopen(req, timeout=12) as r:
                obj = json.load(r)
            if not isinstance(obj, dict) or obj.get('result') != 'success':
                raise ValueError('Coinone public API returned: ' + str(obj)[:240])
            return obj
        except (HTTPError, URLError, TimeoutError, ValueError, json.JSONDecodeError) as e:
            if n == attempts - 1:
                raise RuntimeError(f'Public API failed: {e}') from e
            time.sleep(1.0 * 2**n)
    raise RuntimeError('unreachable')


def parse_bar(obj: dict) -> Bar:
    b = Bar(datetime.fromtimestamp(int(obj['timestamp'])/1000, UTC),
            float(obj['open']),float(obj['high']),float(obj['low']),float(obj['close']),float(obj['quote_volume']))
    if not all(math.isfinite(v) for v in (b.o,b.h,b.l,b.c,b.vol)) or min(b.o,b.h,b.l,b.c)<=0 or b.vol<0:
        raise ValueError('Invalid candle: non-positive price or volume')
    if b.l>min(b.o,b.c) or b.h<max(b.o,b.c) or b.h<b.l:
        raise ValueError('Invalid candle: OHLC inconsistency')
    return b


def only_completed(bars, asof: datetime):
    """Exclude a candle whose 60 seconds had not fully elapsed at asof."""
    return sorted((b for b in bars if b.t + MINUTE <= asof),key=lambda b:b.t)


def fetch_bars(symbol: str, start: datetime, asof: datetime, max_pages=10):
    """Pull historical candles backward to at least start, never beyond asof.
    Coinone chart timestamp query is unix milliseconds of last requested candle.
    Sparse candle periods are left sparse — no fabricated zero-trade candles.
    """
    cursor_ms = int(asof.timestamp()*1000)-1
    cache = {}
    for page in range(max_pages):
        js=request_json(f'/chart/KRW/{symbol.upper()}',{'interval':'1m','size':500,'timestamp':cursor_ms})
        raw=js.get('chart') or []
        if not raw:
            break
        oldest=min(int(item['timestamp']) for item in raw)
        old_len=len(cache)
        for item in raw:
            b=parse_bar(item)
            if start <= b.t and b.t+MINUTE <= asof:
                cache[b.t]=b
        if oldest >= cursor_ms:
            raise RuntimeError('API pagination failed: cursor did not advance backward')
        if oldest <= int(start.timestamp()*1000):
            break
        if len(cache) == old_len and page > 0:
            raise RuntimeError('API pagination produced no new candles')
        cursor_ms=oldest-1
        time.sleep(0.24)
    return sorted(cache.values(), key=lambda b:b.t)


def load_csv(path: Path):
    """Columns: timestamp (Unix ms OR ISO-8601 with timezone), open, high, low, close, quote_volume."""
    arr=[]
    with path.open(encoding='utf-8-sig',newline='') as f:
        for row in csv.DictReader(f):
            ts=row['timestamp']
            d=(datetime.fromtimestamp(int(ts)/1000, UTC) if ts.lstrip('-').isdigit() else datetime.fromisoformat(ts))
            if d.tzinfo is None:
                raise ValueError('ISO timestamp must have timezone, or use Unix milliseconds')
            arr.append(parse_bar({'timestamp':round(d.timestamp()*1000),'open':row['open'],
                                  'high':row['high'],'low':row['low'], 'close':row['close'],
                                  'quote_volume':row['quote_volume']}))
    if len({b.t for b in arr})!=len(arr):
        raise ValueError('Duplicate candle timestamps in CSV')
    return sorted(arr,key=lambda b:b.t)


def contiguous(bars):
    return all(bars[i].t - bars[i-1].t == MINUTE for i in range(1,len(bars)))


def detect(bars, symbol='SOL', move_pct=3.0, volume_mult=3.0,
           min_5m_krw=1_000_000, baseline=30, asof=None):
    """Causal 1m signal: 5m price >= move_pct, 5m turnover,
    last 5m mean quote-volume / previous baseline-min mean >= volume_mult.
    Signals evaluated at CANDLE CLOSE, never inside candle.
    Prices on the next candle are never consulted to generate a signal.
    """
    if asof is not None:
        bars=only_completed(bars,asof)
    out=[]
    # Need five signal candles + `baseline` distinct previous candles.
    for i in range(baseline+5,len(bars)):
        window=bars[i-5:i+1]
        previous=bars[i-5-baseline:i-5]
        if not contiguous(window) or not contiguous(previous+[window[0]]):
            continue
        hist_vol=sum(b.vol for b in previous)/baseline
        if hist_vol<=0:
            continue
        v5=sum(b.vol for b in bars[i-4:i+1])
        ratio=(v5/5)/hist_vol
        pct=100*(bars[i].c/window[0].c-1)
        if pct >= move_pct and ratio >= volume_mult and v5>=min_5m_krw:
            out.append(Signal(bars[i].t+MINUTE,symbol,bars[i].c,pct,ratio,v5,None))
    return out


def dedupe_alerts(signals, cooldown_min=15):
    result=[]
    for s in signals:
        if not result or s.t-result[-1].t >= timedelta(minutes=cooldown_min):
            result.append(s)
    return result


def daily_thresholds(bars, date_str, asof):
    day=datetime.strptime(date_str,'%Y-%m-%d').replace(tzinfo=KST).astimezone(UTC)
    end=min(day+timedelta(days=1),asof)
    rows=[x for x in only_completed(bars,asof) if day<=x.t<end]
    if not rows:return {},None,None
    baseline=rows[0].o  # clearly label: first available 1m candle open
    crossings={}
    for pct in (5,10,20,50,100):
        match=next((b for b in rows if b.c >= baseline*(1+pct/100)),None)
        crossings[pct]=match.t+MINUTE if match else None
    return crossings,baseline,rows


def hypothetical_outcomes(bars, signal, horizons=(5,15,30,60), fee_bps=25,slip_bps=5):
    """Toy fill at NEXT candle open, then horizon candle close (if available).
    Not executable proof: historical spread, orderbook liquidity, and latency unknown.
    """
    future=[b for b in bars if b.t>=signal.t]
    if not future or future[0].t != signal.t:return {}
    entry=future[0].o
    ret={}
    for horizon in horizons:
        exitbar=next((b for b in future if b.t==signal.t+timedelta(minutes=horizon-1)),None)
        if exitbar is None:
            ret[f'{horizon}m']='N/A (not enough contiguous data)';continue
        if not contiguous([b for b in future if signal.t<=b.t<=exitbar.t]) or len([b for b in future if signal.t<=b.t<=exitbar.t]) != horizon:
            ret[f'{horizon}m']='N/A (missing candle)';continue
        before=100*(exitbar.c/entry-1)
        # gross minus implicit spread/slippage/fees on two sides
        buy=entry*(1+slip_bps/10000)
        sell=exitbar.c*(1-slip_bps/10000)
        net=100*(sell*(1-fee_bps/10000)/(buy*(1+fee_bps/10000))-1)
        ret[f'{horizon}m']={'gross_pct':round(before,3),'net_toy_pct':round(net,3)}
    return ret


def market_symbols():
    info=request_json('/markets/KRW')
    markets=info.get('markets') or []
    return sorted([str(x['target_currency']).upper() for x in markets
                   if str(x.get('trade_status'))=='1' and str(x.get('maintenance_status','0'))=='0'])


def risky(symbol: str, asof: datetime):
    return asof.astimezone(KST) >= DELISTING_NOTICE_AT and symbol.upper() in DELISTING_RISK


def book_quality(symbol):
    js=request_json(f'/orderbook/KRW/{symbol}',{'size':5})
    asks=js.get('asks') or []
    bids=js.get('bids') or []
    if not asks or not bids: return {'valid':False,'reason':'empty book'}
    ask=min(float(x['price']) for x in asks)
    bid=max(float(x['price']) for x in bids)
    if ask<=0 or bid<=0 or ask<bid:return {'valid':False,'reason':'invalid book'}
    mid=(ask+bid)/2
    depth=sum(float(x['price'])*float(x['qty']) for x in bids)
    stamp=js.get('timestamp')
    if stamp and abs(datetime.now(UTC).timestamp()*1000-float(stamp))>90_000:
        return {'valid':False,'reason':'stale book'}
    return {'valid':True,'spread_pct':100*(ask-bid)/mid,'bid_depth_krw':depth}


def csv_write(name,fields,rows):
    OUTPUT.mkdir(parents=True,exist_ok=True)
    target=OUTPUT/name
    with target.open('w',newline='',encoding='utf-8-sig') as f:
        w=csv.DictWriter(f,fieldnames=fields)
        w.writeheader();w.writerows(rows)
    return target


def event_report(symbol,date,asof,bars,move,vol_mult,min_krw,cooldown,fee,slip,source='COINONE_PUBLIC_API'):
    bars=only_completed(bars,asof)
    crossed,base,daily=daily_thresholds(bars,date,asof)
    if not daily:
        print('해당 날짜에 완료된 분봉 없음: API 조회 범위/심볼/날짜 확인')
        return None
    earliest=daily[0].t
    sigs=dedupe_alerts([s for s in detect(bars,symbol,move,vol_mult,min_krw,asof=asof)
                        if earliest<=s.t<daily[-1].t+timedelta(minutes=2)],cooldown)
    print('\n===== HISTORICAL EVENT REPLAY · PUBLIC CANDLES ONLY =====')
    print('데이터 원천:',source,'| 종목:',symbol,'| 분석 시점:',fmt_time(asof),'| 날짜:',date)
    print('기준: 당일 첫 수집 1분봉 OPEN:',base,'| 첫 데이터:',fmt_time(earliest))
    print('과거 시장 전체 일람/당시 호가·체결가능성/거래지원 공지는 자동 복원되지 않습니다.')
    for pct,when in crossed.items():
        print(f'+{pct}% 최초 완료봉 마감:',fmt_time(when) if when else '해당 없음')
    print('신호 조건:',f'5분 상승 >={move}%, 최근 5분 분당 거래대금/앞선 30분 평균 >={vol_mult}배, 최근 5분 거래대금 >={min_krw:,.0f}원')
    if risky(symbol,asof):
        print('!! RISK/NO-TRADE: 공식 거래지원 종료 예정 목록에 포함됨. 연구 분석만 허용.')
    print('실제 거래 고려 대상 여부:', '제외 (거래지원 종료 예정)' if risky(symbol,asof) else '공지/호가 추가 심사 필요')
    if not sigs:
        print('해당 규칙으로 감지된 신호 없음. 첫 5% 구간 포착 실패.')
        return {'symbol':symbol,'date':date,'first_alert':None,'crossings':{k:(fmt_time(v) if v else None) for k,v in crossed.items()},'alerts':[]}
    first=sigs[0]
    print('최초 탐지 신호(봉 완료 시각):',fmt_time(first.t),f'신호가 {first.rise_5m_pct:+.2f}% / 거래대금 {first.volume_ratio:.1f}배')
    first5=crossed[5]
    if first5:
        diff=(first.t-first5).total_seconds()/60
        print('첫 +5% 도달 대비:',f'{diff:+.0f}분 (+는 뒤늦게 감지)')
    rows=[]
    for s in sigs:
        out=hypothetical_outcomes(bars,s,fee_bps=fee,slip_bps=slip)
        print('  ',fmt_time(s.t),f'5분상승 {s.rise_5m_pct:+.2f}% / 거래대금 {s.volume_ratio:.1f}배 / 5분거래대금 {s.turnover_5m:,.0f}원','| 다음봉 체결 가정:',out)
        rows.append({'detected_KST':fmt_time(s.t),'symbol':symbol,'close_at_signal':s.close,'move_5m_pct':round(s.rise_5m_pct,4),'volume_ratio':round(s.volume_ratio,3),'turnover_5m_krw':round(s.turnover_5m), 'risk_flag':risky(symbol,asof), 'paper_outcomes':json.dumps(out,ensure_ascii=False)})
    prefix = 'SYNTHETIC_' if source=='SYNTHETIC' else ('USER_CSV_' if source=='USER_CSV' else '')
    path=csv_write(f'{prefix}{symbol}_{date}_event_alerts.csv',list(rows[0]),rows)
    print('저장:',path)
    print('주의: 뒷구간 수익률은 사후 평가 정보. 진입 판단에는 사용하지 않았고, 체결 가능한 수익도 아님.')
    return {'symbol':symbol,'date':date,'first_alert':fmt_time(first.t),'crossings':{k:(fmt_time(v) if v else None) for k,v in crossed.items()},'alerts':rows}


def candidates(symbols,asof,move,vmult,min_krw,pause=0.35,show_errors=True):
    alerts=[]
    failed=[]
    # Scanner processes completed 1m bars; avoid lookahead and stale candle alerts
    start=asof-timedelta(minutes=65)
    for pos,sym in enumerate(symbols,1):
        try:
            bars=fetch_bars(sym,start,asof,max_pages=1)
            sig=detect(bars,sym,move,vmult,min_krw,asof=asof)
            if sig and asof-sig[-1].t <= timedelta(minutes=2):
                latest=sig[-1]
                status='EXCLUDED:DELIST_NOTICE' if risky(sym,asof) else 'RESEARCH_ONLY'
                # Read current orderbook for candidate only, and never for past-asof scan
                depth=None
                if asof >= datetime.now(UTC)-timedelta(minutes=3):
                    try:depth=book_quality(sym)
                    except RuntimeError as e:depth={'valid':False,'reason':str(e)}
                if depth and depth.get('valid') and (depth['spread_pct']>1.0 or depth['bid_depth_krw']<30000):
                    status='EXCLUDED:WIDE_SPREAD_OR_SHALLOW'
                alerts.append((latest,status,depth))
        except (RuntimeError,ValueError,KeyError) as e:
            failed.append((sym,str(e)))
            if show_errors:
                print(f'[{pos}/{len(symbols)}] {sym}: API skipped: {str(e)[:90]}',file=sys.stderr)
        time.sleep(pause)
    alerts.sort(key=lambda x:(x[0].rise_5m_pct,x[0].volume_ratio),reverse=True)
    return alerts, failed


def show_scan(alerts,failed,asof):
    print('시점:',fmt_time(asof),'| 탐지 종목:',len(alerts),'| 조회 실패:',len(failed))
    print('  NOTE: 후보는 매수 추천이 아닌 이상 징후; 호가가 넓거나 거래 종료 예정이면 제외')
    records=[]
    for s,status,depth in alerts:
        spread=round(depth['spread_pct'],3) if depth and depth.get('valid') else None
        print(f'{s.symbol:>10} {fmt_time(s.t)}  5분 {s.rise_5m_pct:+6.2f}%  거래대금 {s.volume_ratio:5.1f}x  {s.turnover_5m:>12,.0f} KRW  {status}  spread={spread}')
        records.append({'symbol':s.symbol,'detected_KST':fmt_time(s.t),'move_5m_pct':round(s.rise_5m_pct,3),
                        'volume_ratio':round(s.volume_ratio,2),'turnover_5m_krw':round(s.turnover_5m),'status':status,'spread_pct':spread})
    if records:
        print('저장:',csv_write('market_scan_alerts.csv',list(records[0]),records))
    if failed:print('부분 결과입니다. 실패 종목이 있어 전체시장 커버리지/순위 보장 불가.')



def replay_day(symbols,date,asof,move,vmult,min_krw,cooldown,fee,slip,pause=0.35):
    """Exploratory cross-sectional replay. Universe = markets listed TODAY.
    No claim of historic full-universe membership or historic execution feasibility.
    Signal uses completed bars; horizon metrics are forward LABELS only.
    """
    day_start=datetime.strptime(date,'%Y-%m-%d').replace(tzinfo=KST).astimezone(UTC)
    day_end=min(day_start+timedelta(days=1),asof)
    if day_end<=day_start:
        raise ValueError('Replay date must be at/before asof')
    horizon_end=day_end+timedelta(minutes=65)
    # Future prices beyond asof MUST NOT be read, even for evaluation.
    horizon_end=min(horizon_end,asof)
    all_rows=[]
    errors=[]
    analyzed=0
    without_alert=0
    for idx,symbol in enumerate(symbols,1):
        try:
            bars=fetch_bars(symbol,day_start-timedelta(minutes=65),horizon_end,max_pages=9)
            if not any(day_start<=b.t<day_end for b in bars):
                raise ValueError('no completed bars that day')
            analyzed+=1
            signals=dedupe_alerts([s for s in detect(bars,symbol,move,vmult,min_krw,asof=day_end)
                                   if day_start<=s.t<day_end],cooldown)
            if not signals:
                without_alert+=1
            for s in signals:
                later=[b for b in bars if s.t<=b.t<s.t+timedelta(minutes=60)]
                complete=bool(len(later)==60 and later[0].t==s.t and contiguous(later))
                # +5% HIGH is an optimistic, not automatically executable future label.
                best_future=100*(max(b.h for b in later)/later[0].o-1) if complete else None
                future_p5=(best_future>=5) if complete else None
                future_return=hypothetical_outcomes(bars,s,(60,),fee,slip).get('60m')
                net60=future_return.get('net_toy_pct') if isinstance(future_return,dict) else None
                all_rows.append({'symbol':symbol,'alert_KST':fmt_time(s.t),'signal_price':s.close,
                                 'move_5m_pct':round(s.rise_5m_pct,3),
                                 'volume_ratio':round(s.volume_ratio,3),
                                 'turnover_5m_krw':round(s.turnover_5m),
                                 'delist_risk_flag':risky(symbol,s.t),
                                 'full_next_60m_available':complete,
                                 'next_60m_high_5pct':future_p5,
                                 'next_60m_max_high_pct':round(best_future,3) if best_future is not None else None,
                                 'next_60m_net_toy_pct':net60})
        except (RuntimeError, ValueError, KeyError) as e:
            errors.append((symbol,str(e)))
            print(f'[{idx}/{len(symbols)}] skipped {symbol}: {str(e)[:90]}',file=sys.stderr)
        time.sleep(pause)
    print('\n==== ALL-SIGNALS REPLAY (EXPLORATORY ONLY) ====')
    print('기간:',date,'| 대상 종목:',len(symbols),'| 성공:',analyzed,'| API 실패:',len(errors))
    print('신호가 없던 종목:',without_alert,'| 발생한 전체 신호:',len(all_rows))
    valid=[r for r in all_rows if r['full_next_60m_available']]
    n_risk=sum(r['delist_risk_flag'] for r in all_rows)
    print('거래지원 종료 예정 위험 표시 신호:',n_risk)
    if valid:
        successes=sum(1 for r in valid if r['next_60m_high_5pct'])
        vals=[r['next_60m_net_toy_pct'] for r in valid if r['next_60m_net_toy_pct'] is not None]
        print(f'후속 60분 데이터를 온전히 갖춘 신호: {len(valid)}개 / 고가 기준 +5% 도달: {successes}개 ({successes/len(valid):.1%})')
        if vals:print(f'60분 뒤 가상 순수익률 평균 (가정): {statistics.mean(vals):+.3f}%')
    else:print('후속 60분 확보된 신호 없음: 예측 성능 판단 불가')
    if all_rows:
        filepath=csv_write(f'market_replay_{date}_signals.csv',list(all_rows[0]),all_rows)
        print('저장:',filepath)
    if errors:print('경고: 누락 종목 존재. 전체 코인에 대한 발견율/승률이라고 해석하면 안 됩니다.')
    print('중요: 시장 목록은 현재 상장 종목 기준, 과거 상장 종목 전체 아님(생존편향).')
    print('중요: 미래 60분 고가 도달은 실현 수익이 아니며, 사후 평가 라벨일 뿐입니다.')
    return all_rows,errors


def demo_bars():
    """Deterministic synthetic pattern with a sudden price+volume acceleration."""
    first=datetime(2026,10,26,0,0,tzinfo=KST).astimezone(UTC)
    bars=[];px=100
    for i in range(120):
        prev=px
        if 50<=i<58:
            px=prev*1.012
            qv=2_000_000
        else:
            px=prev*1.0001
            qv=90_000
        bars.append(Bar(first+i*MINUTE, prev,max(prev,px),min(prev,px),px,qv))
    return bars


def main(argv=None):
    p=argparse.ArgumentParser(description='Coinone Pump Lab V4 | public candles | PAPER/RESEARCH ONLY')
    p.add_argument('mode',choices=['event','scan','watch','replay-day','demo'])
    p.add_argument('--symbol',default='FANC',help='event symbol, default FANC')
    p.add_argument('--date',default='2026-10-26',help='event date KST YYYY-MM-DD')
    p.add_argument('--asof',help='KST YYYY-MM-DD HH:MM; otherwise current time (only completed candles)')
    p.add_argument('--csv',type=Path,help='offline candles CSV for event')
    p.add_argument('--symbols',help='comma-separated markets for scan/watch, e.g. SOL,BTC,FANC')
    p.add_argument('--limit',type=int,default=0,help='scan market count cap; 0=all currently listed markets')
    p.add_argument('--interval-seconds',type=int,default=60,help='watch frequency (>=60)')
    p.add_argument('--loops',type=int,default=0,help='watch iterations; 0=until Ctrl+C')
    p.add_argument('--move-pct',type=float,default=3.0,help='minimum 5-minute price change')
    p.add_argument('--volume-mult',type=float,default=3.0,help='5-minute volume / previous 30-min avg')
    p.add_argument('--min-turnover',type=float,default=1_000_000,help='minimum 5-minute KRW turnover')
    p.add_argument('--cooldown',type=int,default=15,help='minimum time between same-symbol alerts (minutes)')
    p.add_argument('--fee-bps',type=float,default=25,help='assumed per-side fee, basis points')
    p.add_argument('--slip-bps',type=float,default=5,help='assumed per-side slippage, bps')
    a=p.parse_args(argv)
    asof=parse_local_time(a.asof) if a.asof else datetime.now(UTC)
    if a.move_pct<0.1 or a.volume_mult<=0 or a.min_turnover<0 or a.cooldown<0 or a.limit<0:p.error('invalid signal parameters')
    if not (0<=a.fee_bps<=1000 and 0<=a.slip_bps<=1000):p.error('invalid fee/slippage')
    if a.interval_seconds<60:p.error('watch requires >=60-second interval')
    if a.loops<0:p.error('--loops must be >=0')
    print('COINONE PUMP LAB V4 · RESEARCH / PAPER ONLY · PUBLIC GET API · NO LIVE ORDERS')
    print('신호는 완료된 1분봉 종가에서만 발생. 알림은 수익 예측/체결 보장이 아닙니다.')
    if a.mode in ('event','demo'):
        bars=(demo_bars() if a.mode=='demo' else load_csv(a.csv) if a.csv else fetch_bars(a.symbol,datetime.strptime(a.date,'%Y-%m-%d').replace(tzinfo=KST).astimezone(UTC)-timedelta(minutes=70),asof,max_pages=10))
        if a.mode=='demo':
            print('*** SYNTHETIC DATA, NOT REAL COINONE PRICES ***')
            asof=bars[-1].t+MINUTE
        event_report(a.symbol,a.date,asof,bars,a.move_pct,a.volume_mult,a.min_turnover,a.cooldown,a.fee_bps,a.slip_bps,source=('SYNTHETIC' if a.mode=='demo' else 'USER_CSV' if a.csv else 'COINONE_PUBLIC_API'))
        return
    if a.mode=='replay-day':
        syms=[s.strip().upper() for s in a.symbols.split(',') if s.strip()] if a.symbols else market_symbols()
        if a.limit:syms=syms[:a.limit]
        print('Cross-sectional day replay: ',len(syms),'current markets. Not a historical full-universe census.')
        replay_day(syms,a.date,asof,a.move_pct,a.volume_mult,a.min_turnover,a.cooldown,a.fee_bps,a.slip_bps)
        return
    if a.mode=='scan':
        syms=[s.strip().upper() for s in a.symbols.split(',') if s.strip()] if a.symbols else market_symbols()
        if a.limit:syms=syms[:a.limit]
        print('조회 시장 수:',len(syms),'| 공개 API 지연 호출. 대규모 조회는 수 분 소요 가능.')
        alerts,failed=candidates(syms,asof,a.move_pct,a.volume_mult,a.min_turnover)
        show_scan(alerts,failed,asof)
        return
    # watch: explicit list by default to avoid crawling every listing once per minute.
    syms=[s.strip().upper() for s in a.symbols.split(',') if s.strip()] if a.symbols else ['SOL','BTC','ETH','XRP','FANC']
    if a.limit:syms=syms[:a.limit]
    seen={}
    cycles=0
    try:
        while a.loops==0 or cycles<a.loops:
            this_asof=datetime.now(UTC)
            alerts,failed=candidates(syms,this_asof,a.move_pct,a.volume_mult,a.min_turnover,pause=0.25,show_errors=False)
            unseen=[x for x in alerts if x[0].t>seen.get(x[0].symbol,datetime.min.replace(tzinfo=UTC))]
            for s,status,depth in unseen: seen[s.symbol]=s.t
            print('\n관찰:',fmt_time(this_asof),'| 신호:',len(unseen),'| 오류:',len(failed))
            show_scan(unseen,failed,this_asof)
            cycles+=1
            if a.loops==0 or cycles<a.loops:time.sleep(a.interval_seconds)
    except KeyboardInterrupt:
        print('\n관찰 종료 (실제 거래 없음)')

if __name__=='__main__':
    try:
        main()
    except (RuntimeError,ValueError,KeyError,OSError) as e:
        print('ERROR:',e,file=sys.stderr)
        sys.exit(1)

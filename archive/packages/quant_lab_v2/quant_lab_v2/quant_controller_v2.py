#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""KRW quant lab V2: Upbit public market data, backtest and paper trading only.
No API key. NO ORDER ENDPOINTS. Stdlib-only, Python 3.9+.
"""
from __future__ import annotations
import argparse
import csv
import datetime as dt
import html
import json
import math
import os
from pathlib import Path
import random
import statistics
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

BASE = 'https://api.upbit.com'
ROOT = Path(__file__).resolve().parent
OUT = ROOT / 'results'
UTC = dt.timezone.utc
KST = dt.timezone(dt.timedelta(hours=9))
MARKETS = ('KRW-BTC', 'KRW-ETH', 'KRW-SOL', 'KRW-XRP')
FEE = 0.0005    # 0.05% per side. Override if market fees change.
SLIP = 0.0005   # 0.05% per side assumption (not guaranteed execution).
INITIAL = 30000.0
MIN_ORDER_KRW = 5000.0
STOP_PCT = 0.012
TARGET_PCT = 0.024
RISK_FRACTION = 0.01
MAX_EXPOSURE = 0.7
MAX_HOLD_MINS = 20
MAX_LOSS_PCT = 0.10
LOOKBACK = 8
VOLUME_MULT = 0.80


def api(path: str, params: dict, retries: int = 3):
    url = BASE + path + '?' + urllib.parse.urlencode(params)
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, headers={
                'Accept': 'application/json', 'User-Agent': 'QuantLab-PaperOnly/1.0'})
            with urllib.request.urlopen(req, timeout=12) as response:
                return json.load(response)
        except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError) as exc:
            if attempt + 1 == retries:
                raise RuntimeError(f'업비트 공개 API 접속 실패: {exc}') from exc
            time.sleep(min(2 ** attempt, 4))
    raise RuntimeError('API retry exhausted')


def parse_candle(x):
    t = dt.datetime.fromisoformat(x['candle_date_time_utc']).replace(tzinfo=UTC)
    return {'time': t, 'open': float(x['opening_price']),
            'high': float(x['high_price']), 'low': float(x['low_price']),
            'close': float(x['trade_price']), 'volume': float(x['candle_acc_trade_price'])}


def fetch_candles(market: str, bars: int, unit: int = 1):
    """Pagination with exclusive `to`; only fully completed candles returned."""
    got, seen = [], set()
    to = None
    while len(got) < bars + 2:
        params = {'market': market, 'count': min(200, bars + 2 - len(got))}
        if to is not None:
            params['to'] = to
        response = api(f'/v1/candles/minutes/{unit}', params)
        if not response:
            break
        count_new = 0
        for row in response:
            candle = parse_candle(row)
            if candle['time'] not in seen:
                seen.add(candle['time'])
                got.append(candle)
                count_new += 1
        oldest = min(x['candle_date_time_utc'] for x in response)
        to = oldest + 'Z'   # Exclusive end, no double-count of oldest candle
        if count_new == 0:
            break
        time.sleep(0.13)  # comfortably below API group limit
    now = dt.datetime.now(UTC)
    complete = [c for c in got if c['time'] + dt.timedelta(minutes=unit) <= now]
    if not complete:
        raise RuntimeError('완료된 분봉이 없습니다. 거래하지 않습니다.')
    return sorted(complete, key=lambda x: x['time'])[-bars:]


def ticker(market: str):
    info = api('/v1/ticker', {'markets': market})
    if not info:
        raise RuntimeError('현재가 데이터가 비었습니다.')
    x = info[0]
    timestamp_ms = float(x.get('timestamp', 0))
    if timestamp_ms and (dt.datetime.now(UTC).timestamp() * 1000 - timestamp_ms) > 120000:
        raise RuntimeError('120초 이상 오래된 현재가를 받았습니다. 거래 건너뜀')
    return float(x['trade_price'])


def ema(series, period):
    out = []
    v = None
    alpha = 2.0 / (period + 1)
    for x in series:
        v = x if v is None else alpha * x + (1.0 - alpha) * v
        out.append(v)
    return out


def rsi(series, period=14):
    """Wilder RSI based on past and current closes only."""
    result = [None] * len(series)
    if len(series) <= period:
        return result
    gains = [max(series[i] - series[i-1], 0) for i in range(1, period+1)]
    losses = [max(series[i-1] - series[i], 0) for i in range(1, period+1)]
    ag, al = sum(gains)/period, sum(losses)/period
    for i in range(period, len(series)):
        if i > period:
            up, down = max(series[i]-series[i-1], 0), max(series[i-1]-series[i], 0)
            ag = (ag*(period-1)+up)/period
            al = (al*(period-1)+down)/period
        result[i] = 100 if al == 0 else 100 - 100/(1 + ag/al)
    return result


def signal_conditions(candles, strategy='active'):
    """Explainable signal criteria. Each decision depends on finished candle and its past only.

    IMPORTANT: active is more frequent, not proven profitable. breakout is the old-style stricter baseline.
    """
    if strategy not in ('active', 'breakout'):
        raise ValueError('strategy must be active or breakout')
    closes = [x['close'] for x in candles]
    fast_n, slow_n = ((5, 13) if strategy == 'active' else (7, 21))
    fast, slow, rsis = ema(closes, fast_n), ema(closes, slow_n), rsi(closes)
    details = []
    for i, bar in enumerate(candles):
        if i < 30 or rsis[i] is None:
            details.append({'ok': False, 'checks': {'warmup': False}, 'rsi': rsis[i],
                            'fast':fast[i], 'slow':slow[i], 'time':bar['time']})
            continue
        priorvol = sum(x['volume'] for x in candles[i-20:i]) / 20
        if strategy == 'active':
            checks = {
                '추세(EMA5 >= EMA13×0.998)':fast[i] >= slow[i]*0.998,
                '반등(종가 > 직전 종가)': closes[i] > closes[i-1],
                'RSI(38~75)': 38 <= rsis[i] <= 75,
                '거래대금(20봉 평균 55% 이상)': bar['volume'] >= priorvol * 0.55,
            }
        else:
            high = max(x['high'] for x in candles[i-LOOKBACK:i])
            checks = {
                '전고점 돌파(8봉)': closes[i] > high,
                '추세(EMA7 > EMA21)': fast[i] > slow[i],
                'RSI(45~78)': 45 <= rsis[i] <= 78,
                '거래대금(20봉 평균 80% 이상)': bar['volume'] > priorvol*VOLUME_MULT,
            }
        details.append({'ok':all(checks.values()),'checks':checks,'rsi':rsis[i],
                        'fast':fast[i], 'slow':slow[i], 'time':bar['time']})
    return details


def signals(candles, strategy='active'):
    details = signal_conditions(candles, strategy)
    closes=[x['close'] for x in candles]
    fast_n, slow_n=((5,13) if strategy=='active' else (7,21))
    return [x['ok'] for x in details], ema(closes,fast_n), ema(closes,slow_n), rsi(closes)


def print_signal_diagnostics(candles, strategy='active', recent=1):
    details = signal_conditions(candles,strategy)
    for j in range(max(0,len(details)-recent),len(details)):
        entry=details[j]
        status='매수 신호' if entry['ok'] else '매수 대기'
        print(f'[{time_str(entry["time"])}] {strategy} | {status} | RSI={entry["rsi"] if entry["rsi"] is not None else "-"}')
        for key,value in entry['checks'].items():
            print(f'    {"OK" if value else "--"}  {key}')


def position_size(cash, equity, price, fee=FEE):
    budget = min(cash * MAX_EXPOSURE, equity * RISK_FRACTION / STOP_PCT)
    if budget < MIN_ORDER_KRW:
        return 0, 0
    qty = budget / (price * (1 + fee))
    cost = qty * price * (1 + fee)
    return qty, cost


def time_str(t):
    if isinstance(t, str):
        return t
    return t.astimezone(KST).strftime('%Y-%m-%d %H:%M:%S KST')


def backtest(candles, market='KRW-SOL', capital=INITIAL, fee=FEE, slip=SLIP, strategy='active'):
    """Signal at close of t; fill next candle's open, no future knowledge.
    Stops evaluated using subsequent OHLC; if stop and target in one bar, stop wins.
    """
    if len(candles) < 40:
        raise ValueError('최소 40개 이상의 완성된 분봉이 필요합니다.')
    flags, _, _, _ = signals(candles, strategy)
    cash, asset, basis, entry_price = capital, 0.0, 0.0, 0.0
    entry_time, entry_idx = None, None
    trades, equity_curve = [], []
    peak, max_dd = capital, 0.0
    halted = False
    for i, bar in enumerate(candles):
        # Decision uses ONLY the previous fully closed bar.
        # Fill at this bar's open; the current bar's low/high may then trigger a stop.
        if i and not asset and not halted and flags[i-1] and i < len(candles)-1:
            entry_price = bar['open']*(1+slip)
            qty, cost = position_size(cash, cash, entry_price, fee)
            if qty:
                cash -= cost
                asset, basis, entry_time, entry_idx = qty, cost, bar['time'], i
        if asset:
            reason, raw = None, None
            if bar['open'] <= entry_price*(1-STOP_PCT):
                raw, reason = bar['open'], 'GAP_STOP'
            elif bar['open'] >= entry_price*(1+TARGET_PCT):
                raw, reason = bar['open'], 'GAP_TAKE'
            elif bar['low'] <= entry_price*(1-STOP_PCT):
                raw, reason = entry_price*(1-STOP_PCT), 'STOP'
            elif bar['high'] >= entry_price*(1+TARGET_PCT):
                raw, reason = entry_price*(1+TARGET_PCT), 'TAKE'
            elif (bar['time'] - entry_time).total_seconds()/60 >= MAX_HOLD_MINS:
                raw, reason = bar['close'], 'TIME'
            elif i == len(candles)-1:
                raw, reason = bar['close'], 'END'
            if reason:
                exit_price = raw * (1-slip)
                proceeds = asset * exit_price * (1-fee)
                profit = proceeds - basis
                trades.append(dict(market=market, entry=time_str(entry_time), exit=time_str(bar['time']),
                                   buy_price=round(entry_price, 8), sell_price=round(exit_price, 8),
                                   pnl=round(profit, 2), pnl_pct=round(profit/basis*100, 3), reason=reason))
                cash += proceeds
                asset, basis, entry_price, entry_time, entry_idx = 0.0, 0.0, 0.0, None, None
        equity = cash + asset * bar['close'] * (1-fee) if asset else cash
        peak = max(peak, equity)
        max_dd = max(max_dd, (peak-equity)/peak if peak > 0 else 0)
        if equity <= capital * (1-MAX_LOSS_PCT):
            halted = True
        equity_curve.append((bar['time'], equity))
    # Last-bar entry is prevented; last position exits on last candle.
    return {'market': market, 'strategy': strategy, 'capital': capital, 'final': equity_curve[-1][1],
            'pnl': equity_curve[-1][1]-capital, 'returns_pct': (equity_curve[-1][1]/capital-1)*100,
            'trades': trades, 'equity': equity_curve, 'prices': candles,
            'win_rate': (100 * sum(x['pnl']>0 for x in trades)/len(trades) if trades else 0),
            'max_drawdown_pct': max_dd*100, 'halted': halted,
            'buy_hold_pct': (candles[-1]['close']/candles[0]['close']-1)*100,
            'avg_trade_pnl':sum(x['pnl'] for x in trades)/len(trades) if trades else 0,
            'profit_factor': (sum(t['pnl'] for t in trades if t['pnl']>0) / abs(sum(t['pnl'] for t in trades if t['pnl']<0))) if any(t['pnl']<0 for t in trades) else (float('inf') if trades and any(t['pnl']>0 for t in trades) else 0),
            'from': time_str(candles[0]['time']), 'to': time_str(candles[-1]['time'])}


def svg_line(items, width=900, height=200, color='#54d3a4'):
    if not items:
        return '<p>데이터 없음</p>'
    values = [float(x) for x in items]
    lo, hi = min(values), max(values)
    pad = max((hi-lo)*0.12, abs(hi)*0.00001, 0.01)
    lo -= pad; hi += pad
    inner_w = width-40
    inner_h = height-30
    coords = []
    for i,v in enumerate(values):
        x = 20 + inner_w*i/max(1,len(values)-1)
        y = 8 + inner_h*(hi-v)/(hi-lo)
        coords.append(f'{x:.2f},{y:.2f}')
    return (f'<svg viewBox="0 0 {width} {height}" role="img" aria-label="가격 또는 자산 그래프" '
            'style="max-width:100%;height:auto">'
            f'<polyline fill="none" stroke="{color}" stroke-width="2.5" points="{" ".join(coords)}"/>'
            f'<text x="20" y="{height-3}" fill="#9aacc1" font-size="12">최소 {min(values):,.1f} / 최대 {max(values):,.1f}</text></svg>')


def report(result, path):
    trades = result['trades']
    rows = '\n'.join('<tr>' + ''.join(f'<td>{html.escape(str(x.get(col,"")))}</td>' for col in
                ('entry','exit','buy_price','sell_price','pnl','pnl_pct','reason')) + '</tr>' for x in trades)
    if not rows: rows = '<tr><td colspan="7">거래 신호 없음. 수익률 0%는 전략의 성과를 입증하지 않습니다.</td></tr>'
    series = result['equity']
    page = f'''<!DOCTYPE html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    <title>Quant Lab | {html.escape(result['market'])}</title><style>
    body{{background:#0b1220;color:#f4f7fb;font:15px -apple-system,BlinkMacSystemFont,'Segoe UI',sans-serif;margin:0;padding:26px}}
    main{{max-width:1060px;margin:auto}}.muted{{color:#a6b4c6}}h1{{font-size:28px}}h2{{font-size:18px;margin:24px 0 10px}}
    .cards{{display:grid;grid-template-columns:repeat(auto-fit,minmax(155px,1fr));gap:12px}}
    .card,.panel{{background:#162238;border:1px solid #273a53;border-radius:14px;padding:18px}}.label{{color:#a6b4c6;font-size:12px}}
    .value{{font-size:23px;font-weight:750;margin-top:7px}}.chart{{overflow:hidden}}table{{width:100%;border-collapse:collapse;font-size:12px}}
    td,th{{padding:11px;text-align:left;border-bottom:1px solid #273a53}}.wrap{{overflow:auto}}.warn{{border-left:3px solid #f0be69;padding:10px 14px;background:#2a2630}}
    </style></head><body><main><h1>Quant Lab V2 <span class="muted">· {html.escape(result['market'])} / {html.escape(result['strategy'])}</span></h1>
    <p class="muted">과거 데이터 가상 백테스트 · {html.escape(result['from'])} ~ {html.escape(result['to'])}</p>
    <div class="cards">
      <div class="card"><div class="label">최종 가상자산</div><div class="value">₩{result['final']:,.0f}</div></div>
      <div class="card"><div class="label">전략 수익률</div><div class="value">{result['returns_pct']:+.2f}%</div></div>
      <div class="card"><div class="label">거래 수 / 승률</div><div class="value">{len(trades)}회 / {result['win_rate']:.1f}%</div></div>
      <div class="card"><div class="label">최대 낙폭</div><div class="value">-{result['max_drawdown_pct']:.2f}%</div></div>
      <div class="card"><div class="label">거래당 평균 실현손익</div><div class="value">₩{result["avg_trade_pnl"]:+,.0f}</div></div>
      <div class="card"><div class="label">같은 기간 코인 단순 보유 수익률</div><div class="value">{result['buy_hold_pct']:+.2f}%</div></div>
    </div>
    <h2>가상 계좌 평가금 변화</h2><div class="panel chart">{svg_line([v for _,v in series])}</div>
    <h2>가격 변화</h2><div class="panel chart">{svg_line([x['close'] for x in result['prices']],color='#a6a7fa')}</div>
    <h2>완료된 거래 기록</h2><div class="panel wrap"><table><thead><tr><th>진입(KST)</th><th>청산(KST)</th><th>매수가</th><th>매도가</th><th>손익(원)</th><th>손익(%)</th><th>사유</th></tr></thead><tbody>{rows}</tbody></table></div>
    <p class="warn">실거래 아님. 미래 수익 보장 없음. 종가에 신호 확정 → 다음 봉 시가 진입. 수수료 매수·매도 각 0.05%, 가정 슬리피지 매수·매도 각 0.05%. 동일 봉 손절/익절 동시 발생 시 손절 우선. 미체결·스프레드·급변동·유동성 부족은 정확히 재현하지 못함.</p>
    </main></body></html>'''
    path.write_text(page, encoding='utf-8')


def export(result, name):
    OUT.mkdir(exist_ok=True)
    report_path = OUT / f'{name}.html'
    trade_path = OUT / f'{name}_trades.csv'
    report(result, report_path)
    with trade_path.open('w', newline='', encoding='utf-8-sig') as f:
        cols = ('market','entry','exit','buy_price','sell_price','pnl','pnl_pct','reason')
        writer = csv.DictWriter(f, fieldnames=cols)
        writer.writeheader(); writer.writerows(result['trades'])
    return report_path, trade_path


def show_result(result, filename):
    path, csv_path = export(result, filename)
    print(f'\n== {result["market"]} [{result["strategy"]}] | {result["from"]} ~ {result["to"]} ==')
    print(f'원금 {result["capital"]:,.0f}원 -> {result["final"]:,.0f}원 '
          f'({result["returns_pct"]:+.2f}%, {result["pnl"]:+,.0f}원)')
    print(f'거래 {len(result["trades"])}회 | 승률 {result["win_rate"]:.1f}% | '
          f'최대낙폭 {result["max_drawdown_pct"]:.2f}% | 단순보유 {result["buy_hold_pct"]:+.2f}% | '
          f'평균 거래손익 {result["avg_trade_pnl"]:+.1f}원')
    print(f'HTML 보고서: {path}\n거래 내역: {csv_path}')


def synthetic_candles(size=1300):
    """Educational synthetic bars; never presented as real quotes."""
    rng = random.Random(20261026)
    now = dt.datetime(2026, 10, 25, 0, tzinfo=UTC)
    price = 100000.0
    candles = []
    for i in range(size):
        spike = 0.007 if i % 95 == 50 else 0
        daily = rng.gauss(0, 0.0015) + spike
        opening = price
        closing = opening*(1+daily)
        wiggle = opening*abs(rng.gauss(0, 0.00075))
        hi, lo = max(opening,closing)+wiggle, max(1,min(opening,closing)-wiggle)
        volume = max(1e7, rng.gauss(3e8,5e7)) * (2.8 if spike else 1)
        candles.append({'time':now+dt.timedelta(minutes=i), 'open':opening, 'close':closing,
                        'high':hi, 'low':lo, 'volume':volume})
        price=closing
    return candles


def now_iso():
    return dt.datetime.now(UTC).isoformat()


def paper(market, interval=10, reset=False, strategy="active"):
    """Forward paper trading with ticker snapshot fills, 1m CLOSED candle signals.
    Writes JSON and CSV. Never issues actual orders.
    """
    OUT.mkdir(exist_ok=True)
    file = OUT / f'paper_{market}_{strategy}.json'
    events = OUT / f'paper_{market}_{strategy}_trades.csv'
    if file.exists() and not reset:
        state = json.loads(file.read_text(encoding='utf-8'))
        if state['market'] != market or state.get('strategy') != strategy:
            raise RuntimeError('계정 마켓 불일치')
        print('이전 가상 계좌 이어서 사용:', file)
    else:
        if file.exists() and reset:
            backup = OUT / f'paper_{market}_{int(time.time())}.backup.json'
            file.rename(backup)
            print('이전 계좌 백업:', backup)
        candles=fetch_candles(market,100)
        state = {'market': market, 'strategy':strategy, 'cash': INITIAL, 'qty': 0.0,
                 'entry_price': None, 'entry_cost': 0.0, 'entry_time': None,
                 'seen_candle': candles[-1]['time'].isoformat() if candles else None,
                 'started': now_iso(), 'session_pnl': 0, 'events': [],
                 'day_key': dt.datetime.now(KST).date().isoformat(), 'day_equity': INITIAL}
        file.write_text(json.dumps(state, indent=2, ensure_ascii=False), encoding='utf-8')
    print(f'\n[실시간 가상 매매 시작] {market}, 전략={strategy}; 조회간격 {interval}초; Ctrl+C 종료')
    print('실제 주문 없음 | 종료 후 같은 명령으로 재개 | JSON 파일 보존')
    latest = fetch_candles(market,100)
    print_signal_diagnostics(latest,strategy,1)
    d = signal_conditions(latest,strategy)[-1]
    state['signal_summary'] = ('신호 발생, 다음 갱신 대기' if d['ok'] else
                               ', '.join(key for key,value in d['checks'].items() if not value))
    try:
        while True:
            try:
                px = ticker(market)
                moment = dt.datetime.now(UTC)
                asset = float(state['qty'])
                eq = float(state['cash']) + asset*px*(1-FEE)
                today = moment.astimezone(KST).date().isoformat()
                if today != state.get('day_key'):
                    state['day_key'], state['day_equity'] = today, eq
                daily_limit = eq <= state['day_equity']*(1-MAX_LOSS_PCT)
                reason = None
                if asset:
                    age = (moment-dt.datetime.fromisoformat(state['entry_time'])).total_seconds()/60
                    if px <= state['entry_price']*(1-STOP_PCT): reason = 'STOP'
                    elif px >= state['entry_price']*(1+TARGET_PCT): reason = 'TAKE'
                    elif age >= MAX_HOLD_MINS: reason = 'TIME'
                if reason:
                    sold_price = px*(1-SLIP)
                    proceeds = state['qty']*sold_price*(1-FEE)
                    pnl = proceeds-state['entry_cost']
                    state['cash'] += proceeds
                    evt = {'market':market, 'entry':state['entry_time'], 'exit':now_iso(),
                           'buy_price':state['entry_price'], 'sell_price':sold_price,
                           'pnl':round(pnl,2), 'pnl_pct':round(100*pnl/state['entry_cost'],3),
                           'reason':reason}
                    state['events'].append(evt)
                    state.update(qty=0.0, entry_price=None, entry_cost=0, entry_time=None)
                    print(f'\n  [PAPER SELL {reason}] 손익 {pnl:+,.0f}원')
                candles = fetch_candles(market,100)
                if candles and candles[-1]['time'].isoformat() != state.get('seen_candle'):
                    # New completed candle(s) arrived; only the latest closed candle may trigger.
                    candle_time = candles[-1]['time'].isoformat()
                    state['seen_candle'] = candle_time
                    flags, _, _, _ = signals(candles, strategy)
                    equity = state['cash'] + state['qty']*px*(1-FEE)
                    if flags[-1] and not state['qty'] and not daily_limit:
                        buy_px=px*(1+SLIP)
                        qty, cost = position_size(state['cash'],equity,buy_px)
                        if qty:
                            state['cash'] -= cost
                            state.update(qty=qty, entry_price=buy_px, entry_cost=cost, entry_time=now_iso())
                            print(f'\n  [PAPER BUY] {market} 시세 {px:,.4f}원 '
                                  f'매수 평가금 {cost:,.0f}원')
                state['last_ticker'], state['last_update'] = px, now_iso()
                file.write_text(json.dumps(state, indent=2, ensure_ascii=False), encoding='utf-8')
                with events.open('w',newline='',encoding='utf-8-sig') as f:
                    fields=['market','entry','exit','buy_price','sell_price','pnl','pnl_pct','reason']
                    w=csv.DictWriter(f,fieldnames=fields);w.writeheader();w.writerows(state['events'])
                eq=state['cash']+state['qty']*px*(1-FEE)
                print(f'[{moment.astimezone(KST):%H:%M:%S}] {market} '
                      f'{px:,.4f} | 가상 평가자산 {eq:,.0f}원 | '
                      f'총손익 {eq-INITIAL:+,.0f}원 | '
                      f'{"보유중" if state["qty"] else "현금(신호 대기)"}'
                      f'{" | 일손실 한도 도달, 신규매수 정지" if daily_limit else ""}'
                      f'{" | 사유: " + state.get("signal_summary", "") if not state["qty"] else ""}')
            except RuntimeError as e:
                print('[데이터 조회 실패, 매매 판정 건너뜀]', e, file=sys.stderr)
            time.sleep(interval)
    except KeyboardInterrupt:
        print('\n가상매매 종료. 상태 저장 위치:', file)


def main():
    parser = argparse.ArgumentParser(description='업비트 공개 API: 실제 매매 없는 단타 퀀트 실험실')
    parser.add_argument('mode',choices=('demo','backtest','scan','paper','inspect','compare'),help='demo는 합성데이터, 그 외는 공개 API 필요')
    parser.add_argument('--market',choices=MARKETS,default='KRW-SOL')
    parser.add_argument('--bars',type=int,default=1200,help='과거 1분봉 개수(40~5000)')
    parser.add_argument('--interval',type=int,default=15,help='paper 현재가 체크 초 간격 (>=10)')
    parser.add_argument('--reset',action='store_true',help='paper 계좌 초기화 (이전 계좌 백업)')
    parser.add_argument('--strategy',choices=('active','breakout'),default='active',
                        help='active=진입 많음(수익 보장 아님), breakout=돌파 보수형')
    args = parser.parse_args()
    if not (40 <= args.bars <= 5000):parser.error('--bars는 40~5000 사이여야 합니다')
    if args.mode == 'demo':
        print('*** 합성데이터 데모: 실제 2026-10-26 시세나 수익률이 절대 아닙니다 ***')
        show_result(backtest(synthetic_candles(), 'SYNTHETIC-DEMO', strategy=args.strategy), f'synthetic_{args.strategy}')
    elif args.mode == 'backtest':
        cs=fetch_candles(args.market,args.bars)
        print(f'{len(cs)}개의 완성된 실제 분봉 수신')
        show_result(backtest(cs,args.market,strategy=args.strategy),args.market.replace('-','_')+f'_{args.strategy}_backtest')
    elif args.mode == 'scan':
        for market in MARKETS:
            try:
                cs=fetch_candles(market,args.bars)
                show_result(backtest(cs,market,strategy=args.strategy),market.replace('-','_')+f'_{args.strategy}_backtest')
            except (RuntimeError,ValueError) as e:
                print(f'{market} 실패: {e}',file=sys.stderr)
    elif args.mode == 'inspect':
        cs = fetch_candles(args.market, 120)
        print_signal_diagnostics(cs,args.strategy,5)
    elif args.mode == 'compare':
        cs = fetch_candles(args.market,args.bars)
        if len(cs) < 150:
            raise RuntimeError('비교에는 최소 150개 완성봉이 필요합니다')
        cut = int(len(cs)*.70)
        print('** 과거 70% / 이후 30% 순서대로 검증; 별도 기간 백테스트 (지표 워밍업 손실 있음) **')
        for strategy in ('active','breakout'):
            for label, subset in (('in_sample',cs[:cut]),('out_of_sample',cs[cut:])):
                result=backtest(subset,args.market,strategy=strategy)
                print(f'{strategy:<9} {label:<14} 거래 {len(result["trades"]):>3}회 | '
                      f'수익 {result["returns_pct"]:+7.2f}% | 승률 {result["win_rate"]:5.1f}% | '
                      f'평균/거래 {result["avg_trade_pnl"]:+7.1f}원 | 최대낙폭 {result["max_drawdown_pct"]:.2f}%')
        print('주의: 거래 횟수가 적거나 표본이 짧으면 검증 불충분. 파라미터를 결과에 맞춰 계속 수정하면 과최적화 위험.')
    elif args.mode == 'paper':
        if args.interval < 10: parser.error('조회 간격은 최소 10초')
        paper(args.market,args.interval,args.reset,args.strategy)

if __name__=='__main__':
    try:main()
    except (RuntimeError,ValueError) as exc:
        print(f'실행 오류: {exc}',file=sys.stderr)
        sys.exit(1)

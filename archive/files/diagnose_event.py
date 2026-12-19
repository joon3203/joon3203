#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Explain missed historical event alerts. Public GET candles only; NEVER places orders.

Uses the same V4 bar parser and signal formula, with extra information on missing
candles. Historic order-book fillability cannot be inferred from these candles.
"""
import argparse
from datetime import datetime, timedelta
from pathlib import Path
import statistics
from pump_scanner import (KST, UTC, MINUTE, fmt_time, parse_local_time, load_csv,
                          fetch_bars, only_completed, daily_thresholds, detect)


def diagnostic(bars, day, asof, symbol='FANC', move=3.0, volume_mult=3.0,
               min_turnover=1_000_000):
    bars = only_completed(bars, asof)
    crossed, base, daybars = daily_thresholds(bars, day, asof)
    if not daybars:
        print('분봉 데이터가 없습니다.'); return None
    origin = daybars[0].t
    daystart = datetime.strptime(day, '%Y-%m-%d').replace(tzinfo=KST).astimezone(UTC)
    dayend = min(daystart + timedelta(days=1), asof)
    minutes = max(0, int((dayend-daystart).total_seconds()//60))
    missing = max(0, minutes-len(daybars))
    print(f'=== {symbol} {day} 신호 미탐지 진단 ===')
    print(f'수집 완료 분봉 {len(daybars):,}개 / 조사 대상 {minutes:,}분 (미수집·누락 {missing:,}분)')
    print('※ 누락분은 거래가 없어서일 수도, 데이터 조회 범위 때문일 수도 있어 원인을 확정할 수 없음.')
    print(f'기준 가격: 당일 최초 수집 봉 시가 {base:g}원; 첫 분봉 시작: {fmt_time(origin)}')
    print(f'신호 조건: 5분 가격 +{move:g}%, 거래량 배수 {volume_mult:g}x, 5분 거래대금 {min_turnover:,.0f}원')
    print('최초 도달 완료 시각:', ', '.join(f'+{k}%={fmt_time(v) if v else "없음"}' for k,v in crossed.items()))
    target = crossed.get(5)
    if target is None:
        print('당일 +5% 완료봉 없음.'); return None
    targetbar = next((b for b in daybars if b.t + MINUTE == target), None)
    if targetbar is None:
        print('도달 분봉을 찾지 못함.');return None
    previous = next((b for b in reversed(daybars) if b.t < targetbar.t), None)
    print('\n[최초 +5% 기준 봉]')
    print(f'시작 {fmt_time(targetbar.t)} / 완료 {fmt_time(target)}')
    print(f'O={targetbar.o:g} H={targetbar.h:g} L={targetbar.l:g} C={targetbar.c:g}; 거래대금={targetbar.vol:,.0f}원')
    print(f'기준 시가 대비 종가 상승률: {(targetbar.c/base-1)*100:+.2f}%')
    print(f'해당 분봉 시가 대비 종가 상승률: {(targetbar.c/targetbar.o-1)*100:+.2f}%')
    if previous:
        gap = int((targetbar.t-previous.t).total_seconds()/60)
        print(f'직전 수집 분봉: {fmt_time(previous.t)} / 종가 {previous.c:g} / 시간 간격 {gap}분')
        print(f'직전 수집 종가 대비 변화: {(targetbar.c/previous.c-1)*100:+.2f}%')
    else:
        print('이전 분봉 없음')
    bytime = {b.t:b for b in bars}
    # For a signal emitted at target = targetbar.t + 1m, the detector needs
    # bars at t-35,...,t-1 for baseline/window and current bar at t.
    t = targetbar.t
    lookback35 = [bytime.get(t - timedelta(minutes=j)) for j in range(35,0,-1)]
    b5 = [bytime.get(t - timedelta(minutes=j)) for j in range(4,-1,-1)]
    old30 = [bytime.get(t - timedelta(minutes=j)) for j in range(35,5,-1)]
    pricebase = bytime.get(t - timedelta(minutes=5))
    print('\n[17:29 같은 신호 시점에 조건이 성립했는가?]')
    print(f'직전 35개 분봉의 확보: {sum(x is not None for x in lookback35)}/35')
    print(f'최근 5분봉 확보: {sum(x is not None for x in b5)}/5')
    print(f'이전 기준 30분봉 확보: {sum(x is not None for x in old30)}/30')
    if all(x is not None for x in lookback35):
        print('연속성: PASS (35분 연속)')
    else:
        print('연속성: FAIL → 기존 detect()가 이 시점을 검증하지 않고 건너뛸 가능성이 높음')
    if pricebase:
        change = 100*(targetbar.c/pricebase.c-1)
        print(f'5분 변화율 {change:+.2f}% : {"PASS" if change>=move else "FAIL"}')
    else:
        print('5분 가격 변화율: N/A (정확히 5분 전 분봉 없음)')
    if all(x is not None for x in b5):
        q5=sum(x.vol for x in b5)
        print(f'최근 5분 거래대금 {q5:,.0f}원: {"PASS" if q5>=min_turnover else "FAIL"}')
    else:
        print('최근 5분 거래대금: N/A (분봉 누락; 누락을 0원으로 가정하지 않음)')
    if all(x is not None for x in b5+old30):
        q5=sum(x.vol for x in b5)
        meanprev=statistics.mean(x.vol for x in old30)
        if meanprev>0:
            ratio=(q5/5)/meanprev
            print(f'거래대금 배수 {ratio:.2f}x: {"PASS" if ratio>=volume_mult else "FAIL"}')
        else:
            print('거래대금 배수: N/A (이전 평균 거래대금 0원)')
    else:
        print('거래대금 배수: N/A (이전 30분 또는 현재 5분 봉 누락)')
    sigs=detect(bars, symbol, move, volume_mult, min_turnover,asof=asof)
    today=[s for s in sigs if daystart<=s.t<dayend]
    print(f'\n당일 V4 신호 개수: {len(today)}' + (f'; 최초 {fmt_time(today[0].t)}' if today else ''))
    print('주의: 시점에 신호가 있었다 해도 신호는 봉 마감 후에만 관측 가능하며, 동일 봉의 저가에 매수할 수 없음.')
    return {'missing':missing,'target':target,'signals':today}


def main():
    p=argparse.ArgumentParser(description='Coinone Pump Lab V4 diagnostic only; no real orders')
    p.add_argument('--symbol',default='FANC')
    p.add_argument('--date',default='2026-10-26')
    p.add_argument('--csv',type=Path)
    p.add_argument('--asof',help='KST YYYY-MM-DD HH:MM')
    p.add_argument('--move-pct',type=float,default=3.0)
    p.add_argument('--volume-mult',type=float,default=3.0)
    p.add_argument('--min-turnover',type=float,default=1_000_000)
    args=p.parse_args()
    asof=parse_local_time(args.asof) if args.asof else datetime.now(UTC)
    day_start=datetime.strptime(args.date,'%Y-%m-%d').replace(tzinfo=KST).astimezone(UTC)
    bars=load_csv(args.csv) if args.csv else fetch_bars(args.symbol,day_start-timedelta(minutes=70),asof,max_pages=10)
    diagnostic(bars,args.date,asof,args.symbol,args.move_pct,args.volume_mult,args.min_turnover)

if __name__=='__main__':
    main()

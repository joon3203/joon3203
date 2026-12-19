#!/usr/bin/env python3
"""Repeat policies across seeds; outputs per-seed CSV and descriptive group statistics."""
import argparse
import csv
from pathlib import Path
from statistics import mean, stdev
from society import Society

METRICS=['living','trades','alliances','repeated_trade_pairs','gini','average_wealth']

def main():
    p=argparse.ArgumentParser(description='Repeat random and rules for multiple independent random seeds')
    p.add_argument('--repeats',type=int,default=10)
    p.add_argument('--agents',type=int,default=12)
    p.add_argument('--days',type=int,default=15)
    p.add_argument('--out',default='results/benchmark.csv')
    args=p.parse_args()
    if not 1 <= args.repeats <= 1000:p.error('repeats must be between 1 and 1000')
    rows=[]
    for mode in ('rules','random'):
        for seed in range(args.repeats):
            world=Society(num_agents=args.agents,seed=seed,mode=mode)
            report=world.run(args.days)
            rows.append({'mode':mode,'seed':seed,**{k:report['summary'][k] for k in METRICS}})
    out=Path(args.out);out.parent.mkdir(parents=True,exist_ok=True)
    with out.open('w',newline='',encoding='utf-8') as f:
        w=csv.DictWriter(f,fieldnames=['mode','seed']+METRICS);w.writeheader();w.writerows(rows)
    for mode in ('rules','random'):
        r=[row for row in rows if row['mode']==mode]
        print(f'{mode}: n={len(r)} runs')
        for k in METRICS:
            vals=[float(x[k]) for x in r]; sd=stdev(vals) if len(vals)>1 else 0.0
            print(f'  {k:23s} mean {mean(vals):7.3f}   sd {sd:7.3f}   min {min(vals):7.3f}  max {max(vals):7.3f}')
    print('Saved:',out.resolve())

if __name__=='__main__':main()

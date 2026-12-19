#!/usr/bin/env python3
"""Ramanujan 02 command line: python run.py demo | identity ... | sum ... | sequence ..."""
import argparse
import json
from core.ramanujan02 import prove_identity, prove_power_sum, discover_sequence, run_suite

p=argparse.ArgumentParser(description='RAMANUJAN 02 · exact polynomial proof and conjecture lab')
s=p.add_subparsers(dest='task',required=True)
s.add_parser('demo',help='run the suite of exact examples')
a=s.add_parser('identity',help='prove/disprove a polynomial identity')
a.add_argument('lhs');a.add_argument('rhs')
a=s.add_parser('sum',help='prove/disprove sum(k^power,k=1..n)=F(n) by induction')
a.add_argument('power',type=int);a.add_argument('formula')
a=s.add_parser('sequence',help='conjecture based on first values (NOT proof)')
a.add_argument('values',nargs='+',type=int)
a=p.parse_args()
if a.task=='demo': results=run_suite()
elif a.task=='identity': results=[prove_identity(a.lhs,a.rhs)]
elif a.task=='sum': results=[prove_power_sum(a.power,a.formula)]
else: results=[discover_sequence([(i+1,v) for i,v in enumerate(a.values)])]
for result in results:
    print(json.dumps(result.serialize(),ensure_ascii=False,indent=2))

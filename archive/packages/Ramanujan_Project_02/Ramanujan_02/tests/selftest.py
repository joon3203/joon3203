"""Run: python3 tests/selftest.py (stdlib only)"""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'core'))
from ramanujan02 import *

assert prove_identity('(n+1)^2 - n^2','2*n+1').status == 'PROVED'
assert prove_identity('n^2+1','n^2').status == 'DISPROVED'
assert prove_power_sum(3,'(n*(n+1)/2)^2').status == 'PROVED'
assert prove_power_sum(2,'n*(n+1)/2').status == 'DISPROVED'
pts=[(i,i*i) for i in range(1,13)]
assert discover_sequence(pts).status == 'CONJECTURE'
assert reveal_sequence_counterexample(pts,199).status == 'DISPROVED'
assert finite_euler_product().status == 'PROVED_TEMPLATE'
assert limit_gap_counterexample().status == 'DISPROVED'
print('Ramanujan 02 stdlib selftest: 8 assertions passed')

import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'core'))
from ramanujan02 import *

def test_exact_polynomial_proof():
    assert prove_identity('(n+1)^2 - n^2', '2*n+1').status=='PROVED'
    assert prove_identity('n*n+1', 'n*n').status=='DISPROVED'

def test_power_sum_induction():
    assert prove_power_sum(1, 'n*(n+1)/2').status=='PROVED'
    assert prove_power_sum(2, 'n*(n+1)*(2*n+1)/6').status=='PROVED'
    assert prove_power_sum(3, '(n*(n+1)/2)**2').status=='PROVED'
    assert prove_power_sum(2, 'n*(n+1)/2').status=='DISPROVED'

def test_conjecture_vs_counterexample():
    pts=[(n,n*n) for n in range(1,13)]
    assert discover_sequence(pts).status=='CONJECTURE'
    assert reveal_sequence_counterexample(pts,13*13+30).status=='DISPROVED'
    assert reveal_sequence_counterexample(pts,13*13).status=='CONJECTURE'

def test_reject_unsafe():
    for s in ['__import__("os").system("echo unsafe")','n**-1','n/(n+1)','sin(n)']:
        try: parse(s)
        except ValueError: continue
        else: raise AssertionError(s)

def test_limit_gap():
    assert finite_euler_product().status=='PROVED_TEMPLATE'
    assert limit_gap_counterexample().status=='DISPROVED'

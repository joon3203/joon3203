"""Ramanujan 02: exact small-domain conjecture/proof laboratory.

Not a general theorem prover. Every PROVED result is an exact polynomial
identity or a finite-degree induction certificate; finite observations remain
CONJECTURE. Uses only Python 3.11+ standard library.
"""
from __future__ import annotations
from dataclasses import dataclass, asdict
from fractions import Fraction
import ast
import json
from typing import Any

MAX_DEGREE = 30
MAX_TERMS = 200

@dataclass
class Result:
    status: str
    title: str
    explanation: str
    certificate: dict[str, Any]
    def serialize(self) -> dict:
        return asdict(self)

class Polynomial:
    """Sparse exact polynomial in one variable n, coeffs are Fractions."""
    def __init__(self, coeffs=None):
        self.c = {int(k): Fraction(v) for k, v in (coeffs or {}).items() if v}
        self._guard()
    def _guard(self):
        if len(self.c) > MAX_TERMS or any(k < 0 or k > MAX_DEGREE for k in self.c):
            raise ValueError('degree/term budget exceeded')
    @staticmethod
    def constant(value): return Polynomial({0: Fraction(value)})
    @staticmethod
    def variable(): return Polynomial({1: Fraction(1)})
    def __add__(self, other):
        other = to_poly(other); c = dict(self.c)
        for k,v in other.c.items(): c[k] = c.get(k, Fraction(0)) + v
        return Polynomial(c)
    __radd__ = __add__
    def __neg__(self): return Polynomial({k:-v for k,v in self.c.items()})
    def __sub__(self, other): return self + -to_poly(other)
    def __rsub__(self, other): return to_poly(other) - self
    def __mul__(self, other):
        other=to_poly(other); c={}
        for i,a in self.c.items():
            for j,b in other.c.items(): c[i+j]=c.get(i+j,Fraction(0))+a*b
        return Polynomial(c)
    __rmul__ = __mul__
    def __truediv__(self, other):
        other=to_poly(other)
        if any(k != 0 for k in other.c) or not other.c.get(0):
            raise ValueError('Only division by a nonzero numeric constant is allowed')
        return Polynomial({k:v/other.c[0] for k,v in self.c.items()})
    def __pow__(self, n):
        if not isinstance(n,int) or not 0 <= n <= MAX_DEGREE:
            raise ValueError('Exponent must be an integer from 0 to 30')
        ans=Polynomial.constant(1)
        base=self
        while n:
            if n%2: ans=ans*base
            n//=2
            if n: base=base*base
        return ans
    def at(self,n):
        n=Fraction(n)
        return sum((v*n**k for k,v in self.c.items()), Fraction(0))
    def shift_minus_one(self): return sum((Polynomial.constant(-1)+Polynomial.variable())**k*v for k,v in self.c.items())
    def coeffs(self): return {str(k): fmt(v) for k,v in sorted(self.c.items())}

def to_poly(x): return x if isinstance(x, Polynomial) else Polynomial.constant(x)
def fmt(f):
    f=Fraction(f)
    return str(f.numerator) if f.denominator==1 else f'{f.numerator}/{f.denominator}'

def parse(expression: str) -> Polynomial:
    """Safe AST whitelist. NO eval, function calls, or non-polynomial divisions."""
    if not isinstance(expression,str) or len(expression)>500:
        raise ValueError('Expression must be <=500 characters')
    root=ast.parse(expression.strip().replace('^','**'),mode='eval')
    def go(x):
        if isinstance(x,ast.Constant) and type(x.value) is int: return Polynomial.constant(x.value)
        if isinstance(x,ast.Name) and x.id=='n': return Polynomial.variable()
        if isinstance(x,ast.UnaryOp):
            p=go(x.operand)
            if isinstance(x.op,ast.USub): return -p
            if isinstance(x.op,ast.UAdd): return p
        if isinstance(x,ast.BinOp):
            if isinstance(x.op,ast.Pow):
                if not isinstance(x.right,ast.Constant) or type(x.right.value) is not int: raise ValueError('Use a nonnegative integer exponent')
                return go(x.left)**x.right.value
            a,b=go(x.left),go(x.right)
            if isinstance(x.op,ast.Add): return a+b
            if isinstance(x.op,ast.Sub): return a-b
            if isinstance(x.op,ast.Mult): return a*b
            if isinstance(x.op,ast.Div): return a/b
        raise ValueError('Only n, integers, +, -, *, /constant, ^integer and parentheses are allowed')
    return go(root.body)

def prove_identity(lhs: str, rhs: str) -> Result:
    delta=parse(lhs)-parse(rhs)
    if not delta.c:
        return Result('PROVED','다항식 항등식','양변의 차이가 계수별로 정확히 0입니다. n의 모든 값에 성립합니다.',
            {'method':'exact rational polynomial normalization','difference_coefficients':{},'domain':'all rational and real n'})
    for n in range(0, 35):
        if delta.at(n):
            return Result('DISPROVED','반례 발견',f'n={n}에서 좌변과 우변이 다릅니다.',
                {'n':n,'lhs':fmt(parse(lhs).at(n)),'rhs':fmt(parse(rhs).at(n)),
                 'difference_coefficients':delta.coeffs()})
    raise AssertionError('nonzero polynomial degree<=30 must have a witness on grid 0..34')

def prove_power_sum(power: int, closed_form: str) -> Result:
    if type(power) is not int or not 0<=power<=8: raise ValueError('power must be 0..8')
    F=parse(closed_form)
    base=F.at(0)
    delta=F-F.shift_minus_one()-Polynomial.variable()**power
    if base==0 and not delta.c:
        return Result('PROVED','수열 합 공식의 귀납 증명',
             f'F(0)=0이고 F(n)-F(n-1)=n^{power}가 다항식 항등식이므로 모든 자연수 n에서 성립합니다.',
             {'base_F0':'0','step_difference_coefficients':{},'principle':'mathematical induction','n':'all nonnegative integers'})
    witness=0 if base else next((n for n in range(1,35) if delta.at(n)),None)
    return Result('DISPROVED','귀납 조건 불충족','초깃값 또는 귀납 단계에서 등식이 성립하지 않습니다.',
        {'F0':fmt(base),'difference_coefficients':delta.coeffs(),'witness_n':witness})

def interpolate(points: list[tuple[int,int]]) -> Polynomial:
    """Exact Lagrange interpolation; interpolated formula is NOT a proof."""
    if not 2<=len(points)<=9: raise ValueError('Provide 2..9 observations')
    if len({p[0] for p in points}) != len(points): raise ValueError('Duplicate n')
    ans=Polynomial()
    for i,(x,y) in enumerate(points):
        basis=Polynomial.constant(1); denom=Fraction(1)
        for j,(x2,_) in enumerate(points):
            if j!=i: basis=basis*(Polynomial.variable()-x2); denom*=x-x2
        ans=ans+basis*Fraction(y)/denom
    return ans

def discover_sequence(points: list[tuple[int,int]]) -> Result:
    # Prefer the smallest polynomial degree that explains *all* supplied points.
    # Never invent a degree-bound assumption from finite data.
    poly=None
    for degree in range(min(6,len(points)-1)+1):
        trial=interpolate(points[:max(2,degree+1)])
        if all(trial.at(n)==Fraction(v) for n,v in points):
            poly=trial
            break
    if poly is None:
        return Result('INCONCLUSIVE','현재 탐색 공간에서 규칙 미발견',
          '7차 미만의 단일 다항식이 모든 관측값을 설명하지 못했습니다. 이는 규칙 부재의 증명이 아닙니다.',
          {'observations':len(points),'degree_budget':6,'proof_status':'NOT_PROVED'})
    next_n=max(x for x,_ in points)+1
    return Result('CONJECTURE','관측 데이터로부터 가설 생성',
       '관측점과 일치하는 다항식을 구성했지만, 유한 표본만으로 이후 모든 항을 증명할 수 없습니다.',
       {'coefficients':poly.coeffs(),'observations':len(points),'next_n':next_n,'prediction':fmt(poly.at(next_n)),
        'proof_status':'NOT_PROVED'})

def reveal_sequence_counterexample(points, actual_next):
    r=discover_sequence(points)
    if r.status!='CONJECTURE': return r
    pred=Fraction(r.certificate['prediction']); actual=Fraction(actual_next)
    if pred != actual:
        return Result('DISPROVED','보지 않은 항에서 반례 발견','학습 데이터에 완벽히 들어맞는 규칙도 다음 항에서 깨질 수 있습니다.',
         {'n':r.certificate['next_n'],'predicted':fmt(pred),'actual':fmt(actual)})
    return Result('CONJECTURE','새로운 항에서 가설 유지','한 항을 더 맞혔지만 무한한 항에 대한 증명은 아닙니다.',
         {'n':r.certificate['next_n'],'predicted':fmt(pred),'proof_status':'NOT_PROVED'})

def finite_euler_product() -> Result:
    return Result('PROVED_TEMPLATE','유한 오일러 곱의 비영점성',
      '임의의 유한한 소수 집합 S와 Re(s)>0에서 |p^(-s)|=p^(-Re(s))<1이므로 1-p^(-s)≠0. '
      '따라서 유한곱 ∏(1-p^(-s))^(-1)은 0이 아닙니다. '
      '이 증명은 무한곱 또는 해석적 연장의 무영점성을 보장하지 않습니다.',
      {'assumptions':['S finite set of primes','Re(s)>0'],
       'conclusion':'finite Euler product is nonzero',
       'warning':'NOT a proof of zero-free half-plane for full zeta function',
       'formal_kernel_checked':False})

def limit_gap_counterexample() -> Result:
    return Result('DISPROVED','유한곱에서 무한극한으로의 잘못된 추론',
       '모든 N에서 ∏(k=1..N) k/(k+1)=1/(N+1)>0이지만, N→∞일 때 극한은 0입니다. '
       '그러므로 모든 유한곱이 0이 아니라는 사실만으로 무한곱의 극한도 0이 아니라고 결론낼 수 없습니다.',
       {'product_formula':'1/(N+1)','finite_N_nonzero':True,'limit':'0',
        'gap':'Nonzero finite approximations can converge to zero'})

def run_suite() -> list[Result]:
    samples=[(n,n*n) for n in range(1,13)]
    return [
      prove_identity('(n+1)**2 - n**2', '2*n+1'),
      prove_power_sum(1,'n*(n+1)/2'),
      prove_power_sum(2,'n*(n+1)*(2*n+1)/6'),
      prove_power_sum(3,'(n*(n+1)/2)**2'),
      prove_power_sum(2,'n*(n+1)/2'),
      discover_sequence(samples),
      reveal_sequence_counterexample(samples,13**2+30),
      finite_euler_product(), limit_gap_counterexample(),
    ]

if __name__=='__main__':
    for r in run_suite():
        print(json.dumps(r.serialize(),ensure_ascii=False))

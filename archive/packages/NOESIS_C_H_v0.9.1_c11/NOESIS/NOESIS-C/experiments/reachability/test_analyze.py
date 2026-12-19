"""analyze.py 자체 점검. 정답을 아는 모의 기록을 임시로 만들어 판정을 확인한다. 파일로 남기지 않는다."""
import numpy as np, collections
from analyze import models, line, BOUND, NAME
from mechanism import SLOPED
rng=np.random.default_rng(1); C=collections.Counter(); n=100
for m in NAME:
    for _ in range(n):
        rows=[dict(cell=c,d=d,rt=float((900+(250*d if c in SLOPED[m] else 300))*np.exp(.3*rng.standard_normal()))) for c in 'TSN' for d in (2,3,4) for _ in range(32)]
        hit=int(rng.binomial(64,.5 if m=='H' else .95)); M=models(rows,hit,64); C[m]+=min(M,key=M.get)==m
print({NAME[m]:f'{C[m]}/{n}' for m in NAME}); assert min(C[m] for m in NAME)>=85

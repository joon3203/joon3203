"""Finite lemmas for four equally likely independent bits."""
from audit import *
for n in (1,2,3):
    regret=Counter()
    for f in range(1<<(1<<n)):
        best=adaptive(n,f)[0]
        costs=tuple(sorted(fixed(n,f,p)[0]-best for p in permutations(range(n))))
        regret[costs]+=1
        assert not costs[0]
        assert set(costs)<={0,4}
    print(n,regret)

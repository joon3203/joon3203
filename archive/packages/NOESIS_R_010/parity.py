"""For all total Boolean functions cap exhaustive search at four inputs."""
from collections import defaultdict
from math import comb
for k in range(1,5):
    n=1<<k
    groups=defaultdict(list)
    parity=sum((i.bit_count()%2)<<i for i in range(n))
    for f in range(1<<n):
        # symmetric endpoint count records constant 0, mixed, or constant 1
        sig=bytes(((f>>i)&1)+((f>>(i^(1<<j)))&1)
                  for j in range(k) for i in range(n) if not (i>>j)&1)
        groups[sig].append(f)
    pairs=[s for s in groups.values() if len(s)>1]
    assert len(pairs)==1 and sorted(pairs[0])==sorted([parity,parity^((1<<n)-1)])
    print('k',k,'functions',1<<n,'pairs',comb(1<<n,2),'hidden pair',pairs)

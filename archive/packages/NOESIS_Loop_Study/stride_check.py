from collections import Counter
import csv
C=Counter()
for row in csv.DictReader(open('stride.csv')):
    n,k,s,d,a,b=map(int,list(row.values())[:6])
    reads=[s+i*a for i in range(k)]
    writes=[d+i*b for i in range(k)]
    snap=list(range(n))
    for i,j in zip(writes,reads):snap[i]=j
    changed=snap!=[int(x,16) for x in row['origin']]
    # Proof: the earliest future-read collision sees a value copied from a
    # distinct original source, and that output location is written only once.
    clash=any(writes[i] in reads[i+1:] for i in range(k))
    assert clash==changed
    if abs(a)==abs(b)==1:continue
    envelope=max(min(reads),min(writes))<=min(max(reads),max(writes))
    shared=bool(set(reads)&set(writes))
    assert not shared or envelope
    C['total']+=1;C['clash']+=clash
    C['envelope_only']+=envelope and not shared
    C['safe_shared']+=shared and not clash
    C['separate']+=not envelope
print(C)

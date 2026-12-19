"""Enumerate partial assignments directly without following JS transitions."""
import itertools as it,subprocess,json,math,pathlib
subprocess.run(['node','verify.js','--oracle'],check=True)
for idx,(k,r,weighted) in enumerate([(2,2,False),(2,3,False),(2,3,True),(3,2,False)],1):
    file=pathlib.Path('parts%d.json'%idx)
    levels=json.loads(file.read_text())
    rows=list(it.product([0,1],repeat=k+1))
    masks=[]
    for size in range(k+1):
        for pattern in it.product([None,0,1],repeat=k):
            if sum(a is not None for a in pattern)!=size:continue
            mask=[i for i,row in enumerate(rows) if all(a is None or a==b for a,b in zip(pattern,row))]
            masks.append((size,mask[::2],mask[1::2]))
    maps=[{} for _ in levels]
    assert len(levels)==k+1
    for i,d in enumerate(it.product(range(r),repeat=len(rows))):
        v=d[::-1]
        sig=[]
        for size,left,right in masks:
            x=sum(v[j] for j in left);y=sum(v[j] for j in right)
            if weighted:
                g=math.gcd(x,y) or 1
                sig.append((size,x//g,y//g))
            else:sig.append((size,x>0,y>0))
        for h,ref in enumerate(levels):
            obs=tuple(a for a in sig if a[0]<=h)
            got=maps[h].setdefault(obs,len(maps[h]))
            assert got==ref[i],(idx,h,i,got,ref[i])
    print('PASS',idx,'states',i+1,'partitions',[len(m) for m in maps])
    file.unlink()

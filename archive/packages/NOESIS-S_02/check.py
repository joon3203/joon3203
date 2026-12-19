"""Python 3.9+. All integer examples are synthetic. No participant-level data."""
from itertools import product
from csv import writer

def limits(n,k,a,b,r,u=None,v=None,e=None):
    # k forecast first, a/b first successes in respective strata, r total silent revision successes
    assert 0<=k<=n and 0<=a<=k and 0<=b<=n-k and 0<=r<=n
    lo,hi=max(0,r-(n-k)),min(k,r)
    if e is not None:
        # e is a fraction of each stratum, not an overall mean constraint
        h,j=int(e*k),int(e*(n-k))
        lo=max(lo,u-h,r-v-j)
        hi=min(hi,u+h,r-v+j)
    if lo>hi:return None
    z=a+r-max(a+b,r)
    return z-hi,z-lo

def test():
    cases=0
    for n in range(1,11):
        for k in range(n+1):
            for a,b in product(range(k+1),range(n-k+1)):
                vals=[[] for _ in range(n+1)]
                for x,y in product(range(k+1),range(n-k+1)):
                    vals[x+y].append(a+y-max(a+b,x+y))
                for r,items in enumerate(vals):
                    result=limits(n,k,a,b,r)
                    assert result==(min(items),max(items)) and result[0]<=0
                    cases+=1
    print('unrestricted cases:',cases)
    from fractions import Fraction
    count=0
    for n in range(2,8):
        for k in range(1,n):
            for u,v,r,e in product(range(k+1),range(n-k+1),range(n+1),[Fraction(0),Fraction(1,3),Fraction(1)]):
                a,b=k//2,(n-k)//2
                val=[a+y-max(a+b,r) for x,y in product(range(k+1),range(n-k+1)) if x+y==r and abs(x-u)<=e*k and abs(y-v)<=e*(n-k)]
                expected=(min(val),max(val)) if val else None
                assert limits(n,k,a,b,r,u,v,e)==expected
                count+=1
    print('restricted cases:',count)
    with open('sensitivity.csv','w',newline='') as f:
        w=writer(f);w.writerow(['max_shift_pp','lower_gain_pp','upper_gain_pp'])
        for d in range(0,101,2):
            z=limits(100,50,35,15,50,15,35,Fraction(d,100))
            w.writerow([d,*z])
            if d in (0,20,40,80,100):print(d,z)
    assert limits(100,50,35,15,50)==(-15,35)
    # Published aggregate, Roghanizad & Bohns study 1, rounded means per ten requests
    from decimal import Decimal as D
    print('study 1: observed gap minus predicted gap per 10 requests',
          (D('7.15')-D('0.21'))-(D('5.08')-D('5.53')))
if __name__=='__main__':test()

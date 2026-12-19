import csv,collections
from fractions import Fraction
def predict(n,s,d,k,r):
    gap=abs(d-s)
    hazard=0<gap<k and ((d>s) != bool(r))
    out=list(range(n))
    for i in range(k):
        j=i if not hazard else (k-1-((k-1-i)%gap) if r else i%gap)
        out[d+i]=s+j
    return hazard,out
def main():
    counts=collections.Counter();bylen=collections.defaultdict(collections.Counter)
    seen=set()
    for row in csv.DictReader(open('results.csv')):
        n,s,d,k,r=[int(row[x]) for x in ['n','src','dst','length','reverse']]
        key=(n,s,d,k,r);assert key not in seen;seen.add(key)
        hazard,out=predict(*key)
        assert out==[int(x,16) for x in row['origin']]
        errors=int(row['errors']);gap=abs(d-s)
        assert errors==(k-gap if hazard else 0)
        assert int(row['binary_hidden'])==(2**(n-errors) if hazard else 0)
        typ='same' if not gap else 'separate' if gap>=k else 'hazard' if hazard else 'safe_overlap'
        for c in [counts,bylen[n]]:
            c[typ]+=1;c['samples']+=int(row['binary_cases']);c['hidden']+=int(row['binary_hidden'])
    assert len(seen)==sum(2*(n-k+1)**2 for n in range(1,13) for k in range(1,n+1))
    print(counts,len(seen))
    print('hidden',counts['hidden']/counts['samples'])
    with open('by_length.csv','w',newline='') as f:
        w=csv.writer(f);head='same separate safe_overlap hazard samples hidden'.split();w.writerow(['n']+head)
        for n,c in bylen.items():w.writerow([n]+[c[k] for k in head])
if __name__=='__main__':main()

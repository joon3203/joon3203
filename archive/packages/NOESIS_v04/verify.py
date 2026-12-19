"""Independent concrete decision tree, prior ties, and uniform-cost audit."""
import csv,glob
from costs import solve,g,y
from collections import Counter
def rule(w):
    seen=[]
    def check(e):
        seen.append(e)
        return bool(w>>g.index(e)&1)
    if check('AB'):
        answer=check('BE') or (check('CE') and (check('AC') or check('BC')))
    else:
        answer=check('AC') and (check('CE') or (not check('BC') and check('BE')))
    assert answer==y[w]
    return seen
def simple(w):
    # uniform 006: DE AB BD AC CD
    seen=[]
    def test(i):seen.append(i);return bool(w>>i&1)
    ans=test(0) and ((test(1) and test(2)) or (test(3) and test(4)))
    assert ans==bool(w&1 and (w&6==6 or w&24==24))
    return len(seen)
if __name__=='__main__':
    print('006',sum(map(simple,range(32)))/32)
    with open('traces.csv','w',newline='') as f:
        out=csv.writer(f);out.writerow('state gold order'.split())
        for w in range(32):out.writerow([w,int(y[w]),' '.join(rule(w))])
    with open('prices.csv','w',newline='') as f:
        out=csv.writer(f);out.writerow('price fixed_skip adaptive hand_rule'.split())
        for k in range(4,14):
            c=[4,k,4,k,4]
            x,a,_=solve(c)
            hand=sum(sum(c[g.index(e)] for e in rule(w)) for w in range(32))/32
            out.writerow([k/4,x/4,a/4,hand/4])
    for files in [['structure.csv'],sorted(glob.glob('n6m*.csv'))]:
        rows=[r for f in files for r in csv.DictReader(open(f))]
        print(len(rows),Counter((bool(r['bidirectional']),float(r['skip'])>float(r['adaptive'])) for r in rows))
        assert all(bool(r['bidirectional'])==(float(r['skip'])>float(r['adaptive'])) for r in rows)
    rules=list(csv.DictReader(open('switch.csv')))
    assert len(rules)==28
    print('one switch',sum(r['adaptive']==r['once'] for r in rules),sum(r['skip']==r['once'] for r in rules))

"""Python 3.10+. Run directly for the audit, or pass --csv for all 64 rows.
Worlds contain one representative per realized nonzero ABC membership type.
The all-zero type can always be added to keep the universe nonempty.
"""
from itertools import product
import sys, csv
from collections import Counter
R = '<>!&'  # subset, superset, disjoint, overlap
def holds(x,r,y):
    return {'<': x|y==y, '>':x|y==x, '!':not(x&y), '&':bool(x&y)}[r]
worlds = [tuple(sum(1<<t for t in range(1,8) if w>>t&1 and t>>i&1)
                for i in (2,1,0)) for w in range(0,256,2)]
def show(world):
    return ' '.join(f'{t:03b}' for t in range(1,8) if any(s>>t&1 for s in world)) or '000'
def oracle(l,r,q):
    models=sorted(((a,b,c) for a,b,c in worlds if holds(a,l,b) and holds(b,r,c)),
                  key=lambda m:(m[0]|m[1]|m[2]).bit_count())
    assert models
    examples={}
    for m in models:
        examples.setdefault(holds(m[0],q,m[2]),show(m))
    return ('?' if len(examples)==2 else '+' if True in examples else '-',
            examples.get(True,''), examples.get(False,''))
# Independently specified local rules. Reverse traversal flips subset direction.
flip={'<':'>','>':'<','!':'!','&':'&'}
def compose(l,r,mode='full'):
    if mode=='line': return l if l==r and l in '<>' else None
    if mode=='merge' and l==r=='&': return '&'
    if mode=='undirected' and l in '<>' and r in '<>': return '<'
    if l==r=='<': return '<'
    if l==r=='>': return '>'
    if (l,r) in [('<','!'),('!','>')]: return '!'
    if (l,r) in [('&','<'),('>','&')]: return '&'
    return None
def predict(l,r,q,mode='full'):
    f=compose(l,r,mode)
    if mode!='line' and ((l,r,q)==('!','&','>') or (l,r,q)==('&','!','<')): return '-'
    if f==q: return '+'
    if {f,q}=={'!','&'}: return '-'
    return '?'
def audit():
    rows=[]
    modes=['full','line','merge','undirected']
    for l,r,q in product(R,repeat=3):
        gold,yes,no=oracle(l,r,q)
        guesses=[predict(l,r,q,m) for m in modes]
        assert guesses[0]==gold,(l,r,q,gold,guesses)
        assert predict(flip[r],flip[l],flip[q])==gold
        rows.append([l,r,q,gold,yes,no]+guesses)
    if '--csv' in sys.argv:
        csv.writer(sys.stdout).writerows([['AB','BC','AC','gold','true_world','false_world']+modes]+rows)
        return
    print(len(worlds),'worlds',Counter(row[3] for row in rows))
    for j,m in enumerate(modes,6):
        print(m,Counter('correct' if row[j]==row[3] else 'miss' if row[j]=='?' else 'false commitment' for row in rows))
    for l,r in product(R,repeat=2):
        print(l,r, ''.join(predict(l,r,q) for q in R))
    print('two overlaps, query overlap:',oracle('&','&','&'))
if __name__=='__main__': audit()

def propagate(edges,start,end,query):
    """Positive inclusion edges, disjoint pairs, existential witnesses.
    Returns X for inconsistent premises. Distinct witness records may co-refer.
    """
    nodes={start,end}|{v for x,r,y in edges for v in (x,y)}
    up={v:{v} for v in nodes}
    dis=set()
    seeds=[]
    for x,r,y in edges:
        if r=='<': up[x].add(y)
        elif r=='>': up[y].add(x)
        elif r=='!': dis.update([(x,y),(y,x)])
        elif r=='&': seeds.append({x,y})
        else: raise ValueError(r)
    for k in nodes:
        for v in nodes:
            if k in up[v]: up[v].update(up[k])
    def impossible(s):
        return any(x in s and y in s for x,y in dis)
    witnesses=[set().union(*(up[v] for v in s)) for s in seeds]
    if any(map(impossible,witnesses)): return 'X'
    a,b=start,end
    if query in '<>':
        if query=='>': a,b=b,a
        if b in up[a] or impossible(up[a]): return '+'
        if any(a in s and impossible(s|up[b]) for s in witnesses): return '-'
    elif query in '!&':
        if impossible(up[a]|up[b]): return '+' if query=='!' else '-'
        if any({a,b}<=s for s in witnesses): return '-' if query=='!' else '+'
    else: raise ValueError(query)
    return '?'

def extended():
    # Independent enumeration of all 2^15 sets of nonzero ABCD types.
    # Bit w in a truth mask corresponds to world w.
    universe=(1<<32768)-1
    masks={}
    for x,y in [(0,1),(1,2),(2,3),(0,3)]:
        for r in R:
            bad=[t for t in range(1,16) if not holds((t>>x)&1,'!' if r=='&' else r,(t>>y)&1)]
            mask=sum(1<<w for w in range(32768) if all(not (w>>(t-1)&1) for t in bad))
            masks[x,r,y]=universe^mask if r=='&' else mask
    counts=Counter()
    for l,m,r,q in product(R,repeat=4):
        edges=[(0,l,1),(1,m,2),(2,r,3)]
        valid=universe
        for edge in edges: valid &= masks[edge]
        yes=valid&masks[0,q,3]
        gold='X' if not valid else '+' if yes==valid else '-' if not yes else '?'
        counts[gold]+=1
        assert propagate(edges,0,3,q)==gold,(edges,q,gold)
    for l,r,q in product(R,repeat=3):
        assert propagate([(0,l,1),(1,r,2)],0,2,q)==oracle(l,r,q)[0]
    assert propagate([(0,'!',1),(0,'&',1)],0,1,'<')=='X'
    print('4 sets / 32768 worlds / 256 cases',counts)
if __name__=='__main__' and '--csv' not in sys.argv: extended()

"""Two-term projection compiler. Example: python3 compiler.py 3 A01 I12
Term IDs are decimal digits. Endpoints 0 and n-1. --ne requires every term nonempty.
"""
import argparse
from itertools import product
from study import project,solve,encode
def compile_summary(S):
    if not S: raise ValueError('Inconsistent premises')
    words=encode(S).split()
    mark=''.join(row[0] if len(set(row))==1 else '*' for row in zip(*words))
    flags=''.join(str(int(all('1' in w[i:i+2] for w in words))) for i in (0,1))
    return mark,flags
def decode(mark,flags):
    return tuple(i for i in range(8) if all(c in (v,'*') for c,v in zip(mark,f'{i:03b}'))
                 and (flags[0]=='0' or i&6) and (flags[1]=='0' or i&3))
def missed(S):
    m,f=compile_summary(S)
    box=decode(m,'00')
    return [pat for pat in map(''.join,product('01*',repeat=3)) if pat.count('*')==1
         and any(i in box and i not in S for i in decode(pat,'00'))
         and not set(S).intersection(decode(pat,'00'))]
if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('n',type=int,choices=range(2,11))
    ap.add_argument('premises',nargs='*')
    ap.add_argument('--ne',action='store_true')
    a=ap.parse_args()
    ps=[]
    for p in a.premises:
        if len(p)!=3 or p[0] not in 'AEIO' or not p[1:].isdigit() or max(map(int,p[1:]))>=a.n:
            ap.error('Expected e.g. A01 with both digits below n')
        ps.append((p[0],int(p[1]),int(p[2])))
    S=project(a.n,ps,a.ne)
    if not S: print('UNSAT'); raise SystemExit
    m,f=compile_summary(S)
    assert S==decode(m,f)
    print('mark:',m,'flags:',f,'spurious pair patterns from mark alone:',missed(S))
    for key,value in solve(S).items():print(key,value)

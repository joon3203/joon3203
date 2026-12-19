"""NOESIS 0.9.1 독립 정답 계산기와 무작위 대조.
README의 의미 규약만 구현했다. 엔진과 다른 방식(집합·직접 전개)으로 계산한다.
사용: python3 oracle.py <noesis.js 경로> [시드] [문서 수]
"""
import sys, json, random, subprocess, itertools, pathlib, collections
V=list('abc')
PREC={'->':1,'|':2,'^':3,'&':4}
def rnd(r,d,vs):
    x=r.random()
    if d==0 or x<.18: return r.choice(vs) if r.random()<.93 else r.choice([0,1])
    if x<.36: return ('!',rnd(r,d-1,vs))
    if x<.50:
        k=r.choice(['최소','정확','홀수','짝수','줄','고리','망'])
        if k=='망':
            return ('망',[tuple(r.choice(vs) for _ in '12') for _ in range(r.randint(1,3))])
        n=r.randint(3 if k=='고리' else 2,4)
        if k in('최소','정확'): k+=str(r.randint(0,n))
        return ('묶',k,[rnd(r,min(1,d-1),vs) for _ in range(n)])
    return (r.choice(list(PREC)),rnd(r,d-1,vs),rnd(r,d-1,vs))
def show(a):
    """필요한 괄호만 쓴다. 우선순위와 결합 방향까지 시험하기 위해서다."""
    if isinstance(a,(int,str)): return str(a)
    if a[0]=='!':
        s=show(a[1]); return '!'+(f'({s})' if isinstance(a[1],tuple) and a[1][0] in PREC else s)
    if a[0]=='망': return '망['+', '.join(' '.join(p) for p in a[1])+']'
    if a[0]=='묶':
        return a[1]+'['+' '.join(f'({show(x)})' if isinstance(x,tuple) and x[0] in PREC else show(x) for x in a[2])+']'
    o,l,r=a; p=PREC[o]
    def side(x,need): return f'({show(x)})' if isinstance(x,tuple) and x[0] in PREC and PREC[x[0]]<need else show(x)
    return side(l,p+1 if o=='->' else p)+f' {o} '+side(r,p if o=='->' else p+1)
def ev(a,s):
    if isinstance(a,int): return bool(a)
    if isinstance(a,str): return s[a]
    if a[0]=='!': return not ev(a[1],s)
    if a[0]=='망': return any(s[x] and s[y] for x,y in a[1])
    if a[0]=='묶':
        q=[ev(x,s) for x in a[2]]; k=a[1]; c=sum(q)
        if k=='홀수': return c%2==1
        if k=='짝수': return c%2==0
        if k[:2]=='최소': return c>=int(k[2:])
        if k[:2]=='정확': return c==int(k[2:])
        pairs=list(zip(q,q[1:]))+([(q[-1],q[0])] if k=='고리' else [])
        return any(x and y for x,y in pairs)
    l,r=ev(a[1],s),ev(a[2],s)
    return {'->':(not l) or r,'|':l or r,'^':l!=r,'&':l and r}[a[0]]
def names(a,o=None):
    o=set() if o is None else o
    if isinstance(a,str): o.add(a)
    elif isinstance(a,tuple):
        if a[0]=='망': [o.update(p) for p in a[1]]
        elif a[0]=='묶': [names(x,o) for x in a[2]]
        else: [names(x,o) for x in a[1:]]
    return o
def worlds(vs):
    vs=sorted(vs); return [dict(zip(vs,b)) for b in itertools.product([False,True],repeat=len(vs))]
def need_min(conds,test):
    for k in range(len(conds)+1):
        if any(test(c) for c in itertools.combinations(conds,k)): return k
def make(r):
    ass=[rnd(r,2,V) for _ in range(r.choice([0,0,1,1,2,3]))]
    step={v:rnd(r,2,V) for v in V if r.random()<.75}
    tasks=[('판정',rnd(r,3,V)),('비교',rnd(r,2,V),rnd(r,2,V))]
    p=rnd(r,2,V); ren=dict(zip(V,r.sample(['x','y','z'],3)))
    def sub(a):
        if isinstance(a,str): return ren[a]
        if isinstance(a,int): return a
        if a[0]=='망': return ('망',[(ren[x],ren[y]) for x,y in a[1]])
        if a[0]=='묶': return ('묶',a[1],[sub(x) for x in a[2]])
        return (a[0],)+tuple(sub(x) for x in a[1:])
    tasks.append(('대응',p,sub(p) if r.random()<.5 else sub(rnd(r,2,V))))
    for h in r.sample([0,1,2,3,'끝'],2):
        tasks.append(('미래',h,rnd(r,2,V)))
        tasks.append(('보존',h,[rnd(r,1,V) for _ in range(r.randint(1,2))],rnd(r,2,V)))
    doc=['가정 '+show(a) for a in ass]+[f'다음 {k} = {show(v)}' for k,v in step.items()]
    for t in tasks:
        if t[0]=='판정': doc.append('판정 '+show(t[1]))
        elif t[0] in('비교','대응'): doc.append(f'{t[0]} {show(t[1])} ≡ {show(t[2])}')
        elif t[0]=='미래': doc.append(f'미래 {t[1]} {show(t[2])}')
        else: doc.append(f"보존 {t[1]} {';'.join(map(show,t[2]))} / {show(t[3])}")
    return ass,step,tasks,'\n'.join(doc)
def hist(s,step,q,n):
    o=[]
    for _ in range(n+1):
        o.append(ev(q,s)); s={k:(ev(step[k],s) if k in step else s[k]) for k in s}
    return tuple(o)
def check(model,res,count):
    ass,step,tasks,_=model; bad=[]
    def ok(c,what):
        count[what]+=1
        if not c: bad.append(what)
    for t,g in zip(tasks,res):
        if t[0] in('판정','비교'):
            vs=set().union(*[names(x) for x in ass+list(t[1:])]) ; W=worlds(vs)
            P=[w for w in W if all(ev(a,w) for a in ass)]
            c=(lambda w:ev(t[1],w)) if t[0]=='판정' else (lambda w:ev(t[1],w)==ev(t[2],w))
            T=[c(w) for w in P]
            if not P: v='전제 모순'
            elif t[0]=='비교': v='동치' if all(T) else '다름'
            else: v='필연' if all(T) else '반박' if not any(T) else '미정'
            ok(g['verdict']==v,t[0]+' 판정')
            if v in('필연','동치','반박','전제 모순'):
                def fine(sub):
                    Q=[w for w in W if all(ev(a,w) for a in sub)]
                    return not Q if not P else all(c(w)!=(v=='반박') for w in Q)
                ok(len(g['reason'])==need_min(ass,fine),t[0]+' 최소 근거 개수')
            elif t[0]=='판정':
                w=g['witnesses']; ok(len(w)==2 and w[0]['output'][0]!=w[1]['output'][0] and all(all(ev(a,{k:bool(x) for k,x in z['input'].items()}) for a in ass) for z in w),'미정 예시 유효')
        elif t[0]=='대응':
            A,B=sorted(names(t[1])),sorted(names(t[2]))
            if len(A)!=len(B): ok(g['verdict']=='변수 수 다름','대응 개수'); continue
            W=worlds(A); n=0; best=10**9
            for p in itertools.permutations(B):
                m=dict(zip(A,p)); d=sum(ev(t[1],w)!=ev(t[2],{m[k]:x for k,x in w.items()}) for w in W)
                n+=d==0; best=min(best,d)
            ok(g['count']==n and g['differences']==best,'대응 개수')
        else:
            h=t[1]; q=t[-1]; keys=t[2] if t[0]=='보존' else []
            vs=set(step).union(*[names(x) for x in ass+[q]+list(keys)+list(step.values())]); W=worlds(vs)
            P=[w for w in W if all(ev(a,w) for a in ass)]
            if not P: ok(g['verdict']=='전제 모순',t[0]+' 모순'); continue
            N=len(W)**2 if h=='끝' else h
            H=[hist(w,step,q,N) for w in P]
            if t[0]=='미래': ok(len(g['groups'])==len(set(H)),'미래 묶음 수'); continue
            S=[tuple(ev(k,w) for k in keys) for w in P]
            def suff(extra):
                d={}
                return all(d.setdefault((s,)+tuple(w[e] for e in extra),x)==x for s,x,w in zip(S,H,P))
            ok((g['verdict']=='충분')==suff(()),'보존 판정')
            ok(len(g['add'])==need_min(sorted(vs),suff) and suff(tuple(g['add'])),'보존 추가 변수')
            if g['verdict']!='충분':
                a,b=[{k:bool(x) for k,x in z['input'].items()} for z in g['witnesses']]
                x,y=hist(a,step,q,N),hist(b,step,q,N); first=next((i for i in range(N+1) if x[i]!=y[i]),None)
                ok(a in P and b in P and [ev(k,a) for k in keys]==[ev(k,b) for k in keys] and first==g['first'],'보존 반례와 첫 시점')
    return bad
if __name__=='__main__':
    eng=sys.argv[1]; seed=int(sys.argv[2]) if len(sys.argv)>2 else 20261215; n=int(sys.argv[3]) if len(sys.argv)>3 else 2000
    r=random.Random(seed); M=[make(r) for _ in range(n)]
    here=pathlib.Path(__file__).parent
    R=json.loads(subprocess.run(['node',str(here/'batch.js'),eng],input=json.dumps([m[3] for m in M]),capture_output=True,text=True,check=True).stdout)
    count=collections.Counter(); fails=collections.Counter(); first={}; err=collections.Counter()
    for m,g in zip(M,R):
        if 'err' in g: err[g['err']]+=1; first.setdefault('ERR',m[3]); continue
        try: bad=check(m,g['ok'],count)
        except (KeyError,TypeError): count['결과 형식']+=1; bad=['결과 형식']   # 판정이 달라 근거 항목이 없는 경우
        for b in bad: fails[b]+=1; first.setdefault(b,m[3])
    print(f'시드 {seed}, 문서 {n}, 실행 거절 {sum(err.values())}', dict(err.most_common(4)))
    for k,c in sorted(count.items()): print(f'  {k}: {c}건 중 불일치 {fails[k]}')
    print('합계',sum(count.values()),'불일치',sum(fails.values()))
    for k,d in first.items(): print('---',k); print(d)
    if fails or err: sys.exit(1)

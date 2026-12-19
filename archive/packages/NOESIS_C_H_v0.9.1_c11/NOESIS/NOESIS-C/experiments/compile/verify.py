"""정답과 문장 뜻을 진리표와 NOESIS 엔진으로 다시 확인한다. 사용: python3 verify.py <noesis.js> [참가자 수]"""
import sys,json,subprocess,pathlib,itertools,collections
h=pathlib.Path(__file__).resolve().parent; n=sys.argv[2] if len(sys.argv)>2 else '200'
X=json.loads(subprocess.run(['node','-e',f"const c=require('{h}/core.js');let o=[];for(let i=0;i<{n};i++)c.plan('p'+i).forEach(b=>b.items.forEach(x=>o.push(x)));process.stdout.write(JSON.stringify(o))"],capture_output=True,text=True,check=True).stdout)
F={'직접':lambda a,b:f'{a} → {b}','만':lambda a,b:f'!({a} & !{b})','부정':lambda a,b:f'!{b} → !{a}','없다':lambda a,b:f'!({a} & !{b})'}
T={'직접':lambda a,b:not a or b,'만':lambda a,b:b or not a,'부정':lambda a,b:b or not a,'없다':lambda a,b:not(a and not b)}
c=collections.Counter(); docs=[]; ans=[]
for x in X:
    c[x['task']+x['form']]+=1; say=x.get('say') or ['직접']*len(x['E'])
    if x['task']=='번역':
        f=T[say[0]]; W=list(itertools.product([0,1],repeat=2)); c['번역 오류']+=not(all(bool(f(a,b))==(not a or bool(b)) for a,b in W) and any(bool(f(a,b))!=(not b or bool(a)) for a,b in W)); continue
    W=[w for w in itertools.product([0,1],repeat=5) if all(T[s](w[u],w[v]) for s,(u,v) in zip(say,x['E'])) and w[x['s']]==x['on']]
    v={w[x['g']] for w in W}; a=2 if len(v)==2 else v.pop(); c['정답 오류']+=a!=x['ans']
    nm=x['names']; docs.append('\n'.join('가정 '+F[s](nm[u],nm[v]) for s,(u,v) in zip(say,x['E']))+f"\n가정 {'' if x['on'] else '!'}{nm[x['s']]}\n판정 {nm[x['g']]}"); ans.append(a)
R=json.loads(subprocess.run(['node',str(h.parents[2]/'verify/batch.js'),sys.argv[1]],input=json.dumps(docs),capture_output=True,text=True,check=True).stdout)
c['엔진 대조']=len(R); c['엔진 오류']=sum({'필연':1,'반박':0,'미정':2}[r['ok'][0]['verdict']]!=a for r,a in zip(R,ans)); print(dict(c)); assert not(c['번역 오류'] or c['정답 오류'] or c['엔진 오류']); print('통과')

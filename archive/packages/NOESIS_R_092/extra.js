function ordered(names,order){
 return [...order.filter(x=>names.includes(x)),...names.filter(x=>!order.includes(x)).sort()]
}
function graph(edges,s,t,directed){
 const nodes=[...new Set([s,t,...edges.flat()])].sort()
 if(nodes.length>64||edges.length>256)throw Error('그래프는 64개 이름과 256개 길까지 지원해.')
 function bfs(skip=-1,reverse=false){
   const adj=new Map(nodes.map(k=>[k,[]]))
   edges.forEach(([a,b],i)=>{
     if(i===skip)return
     if(reverse)[a,b]=[b,a]
     adj.get(a).push(b);if(!directed)adj.get(b).push(a)
   })
   const start=reverse?t:s,q=[start],prev=new Map([[start,null]])
   for(const u of q)for(const v of adj.get(u))if(!prev.has(v)){prev.set(v,u);q.push(v)}
   let path=[]
   if(!reverse&&prev.has(t))for(let k=t;k!==null;k=prev.get(k))path.unshift(k)
   return {path,seen:q}
 }
 const {path,seen}=bfs(),back=bfs(-1,true).seen,ok=!!path.length
 const ignored=[]
 edges.forEach(([a,b],i)=>{
   let why= s===t?'출발 자체가 목표야.':
     a===b?'자기 자신으로 돌아와.':
     directed&&a===t?'목표에 도착한 뒤에 나가는 길이야.':
     directed&&b===s?'출발로 돌아오는 구간은 지워도 돼.':
     !seen.includes(a)&&(directed||!seen.includes(b))?'출발에서 이 길까지 갈 수 없어.':
     !back.includes(b)&&(directed||!back.includes(a))?'이 길을 지나도 목표까지 갈 수 없어.':
     !ok?'길을 지워도 새 경로가 생기지 않아.':
     bfs(i).path.length?'이 길 없이도 다른 경로가 있어.':null
   if(why)ignored.push({edge:[a,b],why})
 })
 return {verdict:ok?'도달':'도달 불가',path,reachable:seen,ignored,nodes,
   item:{관계:edges.map(e=>e.map(x=>nodes.indexOf(x))),방향:directed,출발:nodes.indexOf(s),목표:nodes.indexOf(t),정답:ok,단계:ok?path.length-1:null,짝:null,단서:null}}
}
function phrase(s,l){
 const patterns=[[/^(\S+) 없이는 (\S+) 안 됨$/,true],[/^(\S+)일 때만 (\S+)$/,true],[/^(\S+?)(?:가|이) 아니면 (\S+)도 아니다$/,true],[/^(\S+?)인데 (\S+?)(?:가|이) 아닌 경우는 없다$/,false],[/^(\S+?)(?:이면|라면|면) (\S+)$/,false],[/^(\S+?)(?:가|이) 아니면 (\S+) 아니다$/,true],[/^(\S+?)인데 (\S+) 아닌 경우는 없다$/,false]]
 for(const [re,flip] of patterns){
   let m=s.match(re);if(!m)continue
   const [a,b]=flip?[m[2],m[1]]:m.slice(1)
   if(namePattern.test(a)&&namePattern.test(b))return a+' -> '+b
 }
 fail(l,'지원하는 문장 틀과 띄어쓰기를 확인해.')
}
// Enumerate minimal forbidden partial assignments. Each is one prime clause.
function grow(src){
 const {ast,names}=parse(src),n=names.length
 if(n>6)throw Error('표준형은 6변수까지 지원해.')
 const truth=table(ast,names),good=ids(truth.length).filter(i=>truth[i]),clauses=[]
 function forbidden(m,v){return !good.some(w=>(w&m)===v)}
 for(let m=0;m<1<<n;m++)for(let v=m;;v=(v-1)&m){
   if(forbidden(m,v)&&ids(n).every(i=>!(m>>i&1)||!forbidden(m^(1<<i),v&~(1<<i)))){
     const terms=names.flatMap((x,i)=>m>>i&1?[(v>>i&1?'!':'')+x]:[])
     clauses.push(terms.length>1?'('+terms.join(' | ')+')':terms[0]||'0')
   }
   if(!v)break
 }
 let canonical=clauses.join(' & ')||'1'
 if(clauses.length>64||canonical.length>800)return {names,verdict:'표준형 출력 한도 초과',size:clauses.length}
 if(table(parse(canonical).ast,names).some((v,i)=>v!==truth[i]))throw Error('표준형 재검증 실패')
 return {names,verdict:canonical,size:clauses.length,warning:normalize(src).replace(/\s/g,'')===canonical.replace(/\s/g,'')?null:'표준 표기와 달라. 뜻은 같아.'}
}
function runScript(source){
 if(source.length>12000)throw Error('문서는 12,000자까지 지원해.')
 let order=[],limit=8,edges=[],directed,extra=[],questions=[],freq=new Map(),declared=new Set(),logic=false
 function record(x){if(x[0]==='v')freq.set(x[1],(freq.get(x[1])||0)+1);else for(let y of x)if(Array.isArray(y))record(y)}
 const lines=source.split(/\r?\n/).map((ln,i)=>{
   const l=i+1,s=normalize(ln.split('#')[0].trim())
   if(!s)return ''
   let [op,...args]=s.split(/\s+/),q=args.join(' ')
   if(op==='순서'){
     if(!args.length||!args.every(x=>namePattern.test(x))||new Set(args).size!==args.length||order.length)fail(l,'순서에 서로 다른 이름을 한 번만 써줘.')
     order=args;return ''
   }
   if(op==='쌍수'){
     if(!/^\d+$/.test(q)||+q<1||+q>100)fail(l,'쌍수는 1~100이야.')
     limit=+q;return ''
   }
   if(op==='길'||op==='도달'){
     let [a,arrow,b]=args
     if(args.length!==3||!namePattern.test(a)||!namePattern.test(b)||!['->','≡','—','--'].includes(arrow))fail(l,'길 가 → 나 또는 길 가 — 나 형식으로 써줘.')
     if(op==='길'){
       let d=arrow==='->'
       if(directed!==undefined&&directed!==d)fail(l,'유향과 무향을 다른 문서에 써줘.')
       directed=d;edges.push([a,b])
     }else questions.push({a,b,l,q,arrow})
     return ''
   }
   if(op==='문장'||op==='표준'){
     if(extra.length>=10)fail(l,'질문은 10개까지야.')
     let r
     if(op==='표준')r=grow(q)
     else{
       let parts=q.split('=').map(x=>x.trim())
       if(parts.length>2)fail(l,'문장 뒤에 = 식을 한 번만 써줘.')
       let structure=phrase(parts[0],l)
       r=parts.length===1?{verdict:structure}:evaluate('비교 '+structure+' ≡ '+parts[1],order,limit)[0]
       r.structure=structure
       if(r.witnesses?.length)r.explain='이 경우 원문은 '+(r.witnesses[0].output[0]?'참':'거짓')+', 옮긴 식은 '+(r.witnesses[0].output[1]?'참':'거짓')+'이야.'
     }
     extra.push({...r,line:l,op,query:q,scope:'독립 검사 · 정의와 가정 제외'});return ''
   }
   logic=true
   if(op==='정의'||op==='다음')declared.add(q.split('=')[0].trim())
   if(s.includes('?')){
     let sides=s.split('?').map(x=>x.trim())
     if(sides.length!==2||!sides[1])fail(l,'물음표 뒤에 식을 적어줘.')
     let [left,right]=sides,h='0',time=right.match(/^@(끝|\d+)\s+(.+)$/)
     if(time){h=time[1];right=time[2]}
     if(!left&&time)fail(l,'시간을 쓸 때는 왼쪽 요약을 지정해. 상수 요약은 1이야.')
     return left?'보존 '+h+' '+left+' / '+right:right.includes('≡')?'비교 '+right:'판정 '+right
   }
   return s
 })
 if(questions.length+extra.length>10)throw Error('질문은 10개까지야.')
 for(const {a,b,l,q,arrow} of questions){
   if(arrow!=='->'&&directed)fail(l,'유향 그래프에서는 도달 가 → 나로 써줘.')
   extra.push({line:l,op:'도달',query:q,scope:'길만 적용 · 한 번에 한 길씩 생략',...graph(edges,a,b,directed??(arrow==='->'))})
 }
 if(!logic&&!extra.length)throw Error('질문을 추가해.')
 // Count raw variable occurrences before expanding definitions.
 let rows=logic?evaluate(lines.join('\n'),order,limit,record):[]
 if(rows.length+extra.length>10)throw Error('질문은 10개까지야.')
 let warnings=[...freq].filter(([k,n])=>n===1&&!declared.has(k)).map(([k])=>k)
 for(let r of rows){r.warnings=warnings;if(r.op==='압축')r.names=ordered(r.names,order)}
 return rows.concat(extra).sort((a,b)=>a.line-b.line)
}
if(typeof module!=='undefined'&&module.exports)module.exports={runScript,parse,compile,compare,val,env,grow,graph}

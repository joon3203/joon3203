'use strict';
const namePattern=/^[가-힣A-Za-z_][가-힣A-Za-z_0-9]{0,13}$/;
function normalize(s){
 return s.replace(/↔|<->/g,'≡').replace(/¬/g,'!').replace(/∧/g,'&').replace(/∨/g,'|').replace(/⊕/g,'^').replace(/→|⇒/g,'->')
}
function fail(line,msg){throw Error(line+'행 · '+msg)}
function readScript(source,record){
 if(source.length>12000)throw Error('문서는 12,000자까지 지원해.')
 const defs=new Map(),steps=new Map(),ass=[],tasks=[],rawNames=new Set()
 const parseAt=(s,l)=>{try{const p=parse(s);if(record)record(p.ast);for(const k of p.names)rawNames.add(k);return p.ast}catch(e){fail(l,e.message)}}
 source.split(/\r?\n/).forEach((ln,i)=>{
  const l=i+1,s=normalize(ln.split('#')[0].trim())
  if(!s)return
  const m=s.match(/^(정의|다음)\s+([^\s=]+)\s*=\s*(.*)$/)
  if(m){
    const [,op,k,v]=m
    if(!namePattern.test(k))fail(l,'이름은 한글·영문·밑줄로 시작하는 14자 이내야.')
    if(defs.has(k)||steps.has(k))fail(l,'이미 선언한 이름이야. '+k)
    if(op==='다음')rawNames.add(k)
    ;(op==='정의'?defs:steps).set(k,{l,ast:parseAt(v,l),expr:v});return
  }
  const z=s.match(/^(가정|판정|비교|대응|압축|미래|보존)\s+(.+)$/)
  if(!z)fail(l,'정의, 가정, 판정, 비교, 대응, 압축, 보존, 다음, 미래 중 하나로 시작해.')
  let [,op,body]=z
  if(op==='가정'){ass.push({l,ast:parseAt(body,l),expr:body});return}
  let h=0
  if(op==='미래'||op==='보존'){
   let q=body.match(/^(\d+|끝)\s+(.+)$/)
   if(!q||q[1]!=='끝'&&+q[1]>255)fail(l,'미래 2 식 또는 미래 끝 식으로 써줘. 숫자는 0~255.')
   h=q[1]==='끝'?null:+q[1];body=q[2]
  }
  if(op==='보존'){
    const sides=body.split('/')
    if(sides.length!==2)fail(l,'보존 1 요약 / 관찰식 형식으로 써줘.')
    const keys=sides[0].split(';')
    if(keys.length>8)fail(l,'요약은 최대 8항이야.')
    tasks.push({op,l,h,body,terms:[sides[1],...keys].map(x=>parseAt(x,l))});return
  }
  let parts=body.split('≡')
  if(parts.length!==((op==='비교'||op==='대응')?2:1))fail(l,'비교와 대응에는 두 식 사이에 ≡ 또는 <-> 가 하나 필요해.')
  tasks.push({op,l,h,body,terms:parts.map(x=>parseAt(x,l))})
 })
 if(defs.size>32||ass.length>10||tasks.length>10)throw Error('정의 32개, 가정 10개, 질문 10개까지 지원해.')
 if(!tasks.length)throw Error('판정, 비교, 대응, 압축 또는 미래를 한 줄 추가해.')
 // Macro expansion counts nodes to prevent exponential expressions.
 function expand(a,trail,l,budget){
  if(++budget.n>1200)fail(l,'정의를 펼치면 너무 커. 식을 나눠줘.')
  if(a[0]==='v'&&defs.has(a[1])){
   if(trail.includes(a[1]))fail(l,'순환 정의 '+[...trail,a[1]].join(' → '))
   return expand(defs.get(a[1]).ast,[...trail,a[1]],l,budget)
  }
  return a.map(p=>Array.isArray(p)?expand(p,trail,l,budget):p)
 }
 const ex=(a,l)=>expand(a,[],l,{n:0})
 for(const d of defs.values())ex(d.ast,d.l)
 for(const d of [...steps.values(),...ass])d.ast=ex(d.ast,d.l)
 for(const t of tasks)t.terms=t.terms.map(a=>ex(a,t.l))
 return {defs,steps,ass,tasks}
}
function vars(a){
 const V=new Set()
 function walk(x){if(x[0]==='v')V.add(x[1]);else x.forEach(y=>{if(Array.isArray(y))walk(y)})}
 walk(a);return [...V].sort()
}
function form(a){
 const [o,b,c]=a
 if(o==='c'||o==='v')return String(b)
 if(o==='!')return '!'+form(b)
 if(o==='m')return pack(b,a.slice(2).map(form))
 return '('+form(b)+' '+o+' '+form(c)+')'
}
function allNames(terms,l,order){
 const names=[...new Set(terms.flatMap(vars))].sort()
 if(names.length>8)fail(l,'한 계산에 필요한 원래 변수는 8개까지야.')
 return ordered(names,order)
}
function firstMinimal(sets,holds){
 for(let k=0;k<=sets.length;k++)for(let mask=0;mask<1<<sets.length;mask++)if(pop(mask)===k){
  const r=sets.filter((_,i)=>mask>>i&1)
  if(holds(r))return r.map(s=>s.expr)
 }
 throw Error('근거 계산에 실패했어.')
}
function entail(t,ass,order){
 const names=allNames([...ass.map(x=>x.ast),...t.terms],t.l,order)
 const worlds=ids(1<<names.length).map(w=>env(names,w))
 const base=ass.map(d=>({...d,truth:worlds.map(x=>val(d.ast,x))}))
 const a=worlds.map(x=>t.terms.map(q=>val(q,x)))
 const claim=a.map(z=>t.op==='비교'?z[0]===z[1]:!!z[0])
 const all=ids(worlds.length).sort((a,b)=>pop(a)-pop(b))
 const ok=all.filter(i=>base.every(x=>x.truth[i]))
 const yes=ok.filter(i=>claim[i]),no=ok.filter(i=>!claim[i])
 const verdict=!ok.length?'전제 모순':t.op==='비교'?no.length?'다름':'동치':!no.length?'필연':!yes.length?'반박':'미정'
 const witnesses=(t.op==='비교'?[no[0]]:[yes[0],no[0]]).filter(i=>i!==undefined).map(i=>({input:worlds[i],output:a[i]}))
 let reason=null
 if(!ok.length||!no.length||(t.op==='판정'&&!yes.length)){
   let bad=all.filter(i=>!ok.length||claim[i]!==!!yes.length)
   reason=firstMinimal(base,s=>bad.every(i=>s.some(d=>!d.truth[i])))
 }
 return {verdict,names,possible:ok.length,total:worlds.length,yes:yes.length,no:no.length,reason,witnesses}
}
function align(t,order){
 const [a,b]=t.terms,A=allNames([a],t.l,order),B=allNames([b],t.l,order)
 if(A.length!==B.length)return {verdict:'변수 수 다름',left:A,right:B,count:0}
 const n=A.length,X=table(a,A),Y=table(b,B),lim=X.length,L=Math.ceil(lim/32)
 const bits=row=>{let z=new Uint32Array(L);row.forEach((x,i)=>z[i>>>5]|=x<<(i&31));return z}
 const target=bits(X),buf=[bits(Y),...ids(n).map(()=>new Uint32Array(L))]
 const masks=[0xaaaaaaaa,0xcccccccc,0xf0f0f0f0,0xff00ff00,0xffff0000]
 // Exchange two input coordinates in the packed truth table.
 function swap(x,y,i,j){
   if(i===j){y.set(x);return}
   if(j<5){
     let d=(1<<j)-(1<<i),mask=masks[i]&~masks[j]
     for(let k=0;k<L;k++){let v=x[k],m=(v^(v>>>d))&mask;y[k]=v^m^(m<<d)}
   }else{
     let h=1<<(j-5)
     if(i<5){
       let d=1<<i
       for(let k=0;k<L;k++)if(!(k&h)){
         let m=(x[k]^(x[k+h]<<d))&masks[i]
         y[k]=x[k]^m;y[k+h]=x[k+h]^(m>>>d)
       }
     }else{
       let f=1<<(i-5)
       for(let k=0;k<L;k++)y[k]=x[!!(k&f)===!!(k&h)?k:k^f^h]
     }
   }
 }
 let count=0,best=lim+1,visited=0,p=ids(n),win
 function search(i){
   if(i>=n-1){
     let err=0;visited++
     for(let k=0;k<L;k++){
       let v=buf[i][k]^target[k]
       v-=(v>>>1)&0x55555555;v=(v&0x33333333)+((v>>>2)&0x33333333)
       err+=(((v+(v>>>4))&0x0f0f0f0f)*0x01010101)>>>24
       if(err && err>=best)return
     }
     if(!err)count++
     if(err<best){best=err;win=p.slice()}
     return
   }
   for(let j=i;j<n;j++){
     let tmp=p[i];p[i]=p[j];p[j]=tmp
     swap(buf[i],buf[i+1],i,j);search(i+1)
     p[j]=p[i];p[i]=tmp
   }
 }
 search(0)
 const witnesses=[]
 if(best)for(let w=0;w<lim;w++){
   let u=win.reduce((s,j,i)=>s|(((w>>i)&1)<<j),0)
   if(X[w]!==Y[u]){witnesses.push({input:env(A,w),other:env(B,u),output:[X[w],Y[u]]});break}
 }
 return {verdict:count?'같은 구조':'다른 구조',left:A,right:B,count,visited,match:A.map((x,i)=>[x,B[win[i]]]),differences:best,total:lim,witnesses}
}
function forecast(t,steps,ass,order,limit){
 const names=allNames([...t.terms,...ass.map(d=>d.ast),...Array.from(steps).flatMap(([k,d])=>[['v',k],d.ast])],t.l,order)
 const states=ids(1<<names.length),worlds=states.map(w=>env(names,w))
 const next=worlds.map(x=>names.reduce((v,k,i)=>v|((steps.has(k)?val(steps.get(k).ast,x):x[k])<<i),0))
 const values=worlds.map(x=>val(t.terms[0],x))
 const initial=states.filter(i=>ass.every(d=>val(d.ast,worlds[i])))
 if(!initial.length)return {verdict:'전제 모순',names,possible:0}
 let cls=values.slice(),counts=[new Set(initial.map(i=>cls[i])).size],depth=0,stable=false
 while(depth<(t.h??states.length)){
    const groups=new Map()
    let refined=states.map(i=>{let key=cls[i]+','+cls[next[i]];if(!groups.has(key))groups.set(key,groups.size);return groups.get(key)})
    if(groups.size===new Set(cls).size){stable=true;break}
    cls=refined;depth++;counts.push(new Set(initial.map(i=>cls[i])).size)
 }
 if(t.op==='보존'){
    let summaries=worlds.map(x=>t.terms.slice(1).map(a=>val(a,x)).join(''))
    const buckets=ids(names.length+1).map(()=>[]),conflicts=new Set();let pairCount=0
    let pair,dist=Infinity
    for(let i of initial)for(let j of initial)if(i<j&&summaries[i]===summaries[j]&&cls[i]!==cls[j]){
      conflicts.add(i^j);pairCount++
      const bin=buckets[pop(i^j)]
      if(bin.length<limit)bin.push([i,j])
      if(pop(i^j)<dist){dist=pop(i^j);pair=[i,j]}
    }
    const sufficient=!conflicts.size
    const add=firstMinimal(names.map((v,i)=>({expr:v,bit:1<<i})),r=>{
       let mask=r.reduce((m,x)=>m|x.bit,0)
       for(let d of conflicts)if(!(mask&d))return false
       return true
    })
    const data={verdict:sufficient?'충분':'정보 손실',h:t.h,possible:initial.length,names,add,classes:counts[counts.length-1]}
    data.pairCount=pairCount
    data.pairs=buckets.flat().slice(0,limit).map(pair=>{
      const row={distance:pop(pair[0]^pair[1])}
      let [i,j]=pair,k=0
      while(values[i]===values[j]&&k<=depth){i=next[i];j=next[j];k++}
      if(k>depth)throw Error('구별 시점 검증 실패')
      row.first=k;row.summary=summaries[pair[0]]
      row.witnesses=pair.map((id,z)=>{
        let history='',s=id
        for(let h=0;h<=k;h++){history+=values[s];s=next[s]}
        return {input:worlds[id],output:[values[z?j:i]],history}
      })
      return row
    })
    if(pair)Object.assign(data,data.pairs[0])
    return data
 }
 const groups=new Map()
 for(let i of initial){
    if(!groups.has(cls[i])){
     let s=i,history=''
     for(let k=0;k<=(t.h??depth);k++){history+=values[s];s=next[s]}
     groups.set(cls[i],{history,states:[]})
    }
    groups.get(cls[i]).states.push(names.map(k=>worlds[i][k]).join('')||'∅')
 }
 return {verdict:groups.size+'개 묶음',names,possible:initial.length,h:t.h,depth,stable,counts,groups:[...groups.values()]}
}
function evaluate(source,order,limit,record){
 const {defs,steps,ass,tasks}=readScript(source,record)
 return tasks.map(t=>{
   let data,scope='전체 입력'
   if(t.op==='미래'||t.op==='보존'){data=forecast(t,steps,ass,order,limit);scope=ass.length?'가정은 출발점에만 적용':'모든 출발점'}
   else if(t.op==='압축'){
    let x=form(t.terms[0]);if(x.length>800)fail(t.l,'압축은 정의를 펼친 뒤 800자까지야.')
    let r=compile(x);data={verdict:r.code,kind:r.kind,q:r.q,edges:r.edges,layout:r.layout,total:r.raw.length,names:r.names};scope='전제 없이 동치 검사'
   }else if(t.op==='대응'){data=align(t,order);scope='전제 없이 이름만 바꿔 비교'}
   else {data=entail(t,ass,order);scope=ass.length?'가정 '+ass.length+'개 적용':'전체 입력'}
   const ops=a=>Number(!["v","c"].includes(a[0]))+a.reduce((n,x)=>n+(Array.isArray(x)?ops(x):0),0)
   const terms=[...t.terms,...(["압축","대응"].includes(t.op)?[]:ass.map(a=>a.ast)),...(["미래","보존"].includes(t.op)?[...steps.values()].map(d=>d.ast):[])]
   data.H={작업:t.op,변수수:data.left?Math.max(data.left.length,data.right.length):data.names.length,논리연산수:terms.reduce((n,x)=>n+ops(x),0),되풀이:1}
   return {line:t.l,op:t.op,query:t.body,scope,...data}
 })
}

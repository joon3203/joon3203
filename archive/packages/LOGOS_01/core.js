'use strict'
const L=(()=>{
const key=JSON.stringify,own=(d,k)=>Object.hasOwn(d,k)
function check(ok,s){if(!ok)throw Error(s)}
const isName=x=>typeof x==='string'&&/^[가-힣A-Za-z_][가-힣A-Za-z_0-9]{0,30}$/.test(x)
function build(doc){
 const {sorts,worlds,root,links,pred,facts,assume,A,B}=doc
 const list=(a,max=20)=>Array.isArray(a)&&a.length<=max&&a.every(isName)&&new Set(a).size===a.length
 check(list(worlds,12)&&worlds.includes(root),'기준 세계와 세계 목록을 확인해 줘.')
 for(let d of [sorts,links,pred])check(d&&typeof d==='object'&&!Array.isArray(d)&&Object.keys(d).every(isName),'종류·세계 관계·술어 이름 확인')
 for(let a of Object.values(sorts))check(list(a,20)&&a.length,'각 종류의 대상은 1~20개, 중복 없이 지정해.')
 for(let sig of Object.values(pred))check(Array.isArray(sig)&&sig.length<=6&&sig.every(s=>own(sorts,s)),'술어의 인자 종류 확인')
 const next=new Map()
 for(let [r,edges] of Object.entries(links)){
  check(Array.isArray(edges)&&edges.every(e=>Array.isArray(e)&&e.length===2&&e.every(w=>worlds.includes(w))),'세계 연결 확인')
  for(let w of worlds)next.set(key([r,w]),[...new Set(edges.filter(e=>e[0]===w).map(e=>e[1]))])
 }
 const slots=new Map(),unknown=[]
 check(Array.isArray(facts)&&facts.length<=3000,'사실 목록 확인')
 facts.forEach(([w,p,args,v])=>{
  check(worlds.includes(w)&&own(pred,p)&&Array.isArray(args)&&args.length===pred[p].length&&args.every((x,i)=>sorts[pred[p][i]].includes(x)),'사실의 세계·술어·인자 확인')
  check([0,1,'?'].includes(v),'값은 0, 1 또는 ?')
  let id=key([w,p,...args]);check(!slots.has(id),'사실 중복 '+id)
  slots.set(id,v==='?'?2+unknown.length:v)
  if(v==='?')unknown.push([w,p,...args])
 })
 check(unknown.length<=16,'미정 사실은 16개까지 지원해.')
 check(Array.isArray(assume)&&assume.length<=30,'전제는 30개까지')
 let cost=0
 function compile(f,w,bound,depth=0,skip=false){
  check(++cost<=50000&&depth<=48,'펼친 식이 너무 커. 범위를 줄여 줘.')
  check(Array.isArray(f)&&f.length,'식을 배열로 작성해 줘.')
  const [op,x,y,z]=f,sub=(v,at=w,b=bound)=>compile(v,at,b,depth+1,skip)
  const ar=n=>check(f.length===n+1,op+'의 인자 수 확인')
  function term(t){
   if(typeof t==='string'&&bound.has(t))return bound.get(t)
   check(Array.isArray(t)&&t.length===2&&typeof t[0]==='string'&&own(sorts,t[0])&&sorts[t[0]].includes(t[1]),'묶이지 않은 변수 또는 잘못된 상수 '+key(t))
   return t
  }
  if(op==='atom'){
   check(typeof x==='string'&&own(pred,x),'정의되지 않은 술어 '+x);ar(1+pred[x].length)
   let id=key([w,x,...f.slice(2).map((t,i)=>{let a=term(t);check(a[0]===pred[x][i],'인자 종류 불일치 '+x);return a[1]})])
   if(skip)return ()=>false
   check(slots.has(id),'누락된 사실 '+id+' · 미정이면 ?로 명시해.')
   const v=slots.get(id);return v<2?()=>!!v:m=>!!(m&(1<<(v-2)))
  }
  if(op==='='){ar(2);let a=term(x),b=term(y);check(a[0]===b[0],'동일성은 같은 종류만');return ()=>a[1]===b[1]}
  if(op==='not'){ar(1);let a=sub(x);return m=>!a(m)}
  if(['and','or','if','iff'].includes(op)){
   ar(2);let a=sub(x),b=sub(y)
   return {and:m=>a(m)&&b(m),or:m=>a(m)||b(m),if:m=>!a(m)||b(m),iff:m=>a(m)===b(m)}[op]
  }
  if(op==='all'||op==='some'){
   ar(3);check(isName(x)&&!bound.has(x)&&typeof y==='string'&&own(sorts,y),'변수 중복 또는 종류 오류')
   const fs=sorts[y].map(v=>sub(z,w,new Map(bound).set(x,[y,v])))
   return op==='all'?m=>fs.every(f=>f(m)):m=>fs.some(f=>f(m))
  }
  if(op==='box'||op==='dia'){
   ar(2);check(typeof x==='string'&&own(links,x),'세계 관계를 지정해.')
   let ws=next.get(key([x,w]))
   // Even unreachable branches must be well typed.
   if(skip||!ws.length){compile(y,w,bound,depth+1,true);return ()=>op==='box'}
   let fs=ws.map(at=>sub(y,at))
   return op==='box'?m=>fs.every(f=>f(m)):m=>fs.some(f=>f(m))
  }
  throw Error('지원하지 않는 연산 '+op)
 }
 const [a,b,...pre]=[A,B,...assume].map(f=>compile(f,root,new Map()))
 check(cost*2**unknown.length<=18000000,'검사량 한도 초과. 빈칸이나 식을 줄여 줘.')
 return {unknown,eval:m=>pre.every(f=>f(m))?[+a(m),+b(m)]:null}
}
function run(d){
 let {unknown,eval:fn}=build(d),counts=[0,0,0,0],first=[null,null,null,null]
 for(let m=0;m<2**unknown.length;m++){
  let x=fn(m);if(!x)continue
  let i=2*x[0]+x[1];counts[i]++;if(first[i]===null)first[i]=m
 }
 return {unknown,counts,first,total:counts.reduce((a,b)=>a+b,0)}
}
return {build,run}
})()
if(typeof module!=='undefined')module.exports=L

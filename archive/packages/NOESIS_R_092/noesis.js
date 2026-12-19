"use strict";
function parse(src){
 if(!src.trim()||src.length>800)throw Error('1~800자로 식을 입력해줘.');
 const re=/\s+|&&|\|\||->|[!&|^()[\],]|[01]|[A-Za-z가-힣_][A-Za-z가-힣_0-9]*/gy;
 let toks=[],at=0;
 while(at<src.length){re.lastIndex=at;let m=re.exec(src);if(!m)throw Error((at+1)+'번째 문자 확인 · '+src[at]);at=re.lastIndex;if(m[0].trim())toks.push(m[0])}
 let i=0,names=[],t=()=>toks[i],take=()=>toks[i++],need=x=>{if(take()!==x)throw Error(x+' 기호가 필요해.')};
 function atom(){
   let k=take();if(!k)throw Error('식이 끝나기 전에 항이 필요해.');
   if(k==='!')return ['!',atom()];
   if(k==='('){let r=expr(1);need(')');return r}
   if(k==='0'||k==='1')return ['c',+k];
   if(!/^[A-Za-z가-힣_]/.test(k))throw Error(k+' 앞에 항이 필요해.');
   if(t()==='['){
     if(k==='망'){
       take();let pairs=[];
       do{
         if(pairs.length)need(',');
         const l=take(),r=take();
         for(let name of [l,r]){
           if(!name||!/^[A-Za-z가-힣_]/.test(name)||name.length>14)throw Error('망에는 두 이름씩 쓰고 쌍 사이에 쉼표를 넣어.');
           if(!names.includes(name))names.push(name)
         }
         if(names.length>8||pairs.length>=28)throw Error('망은 최대 8개 변수, 28쌍까지 지원해.');
         pairs.push(['&',['v',l],['v',r]])
       }while(t()!==']');
       need(']');return pairs.reduce((l,r)=>['|',l,r])
     }
     if(!/^(고리|줄|홀수|짝수|최소[0-8]|정확[0-8])$/.test(k))throw Error('알 수 없는 묶음 '+k);
     take();let args=[];
     while(t()!==']'){
       if(!t())throw Error('닫는 ]가 필요해.');
       args.push(atom());if(t()===','){take();if(t()===']')throw Error('쉼표 뒤 항이 필요해.')}
     }
     need(']');if(args.length<(k==='고리'?3:k==='줄'?2:1)||args.length>8)throw Error('묶음의 항 수 확인 · 고리는 3개 이상, 줄은 2개 이상, 최대 8개.');
     return ['m',k,...args]
   }
   if(k.length>14)throw Error('이름은 최대 14자야.');
   if(!names.includes(k))names.push(k);
   if(names.length>8)throw Error('변수는 최대 8개까지 지원해.');
   return ['v',k]
 }
 function expr(min){
   let left=atom();
   while(t()){let op=t(),rank={'->':1,'|':2,'||':2,'^':3,'&':4,'&&':4}[op];
     if(typeof rank!=='number'||rank<min)break;
     take();left=[op,left,expr(rank+(op!=='->'?1:0))]}
   return left
 }
 const ast=expr(1);if(t())throw Error('연산자나 괄호 확인 · '+t());
 return {ast,names:names.sort()}
}
function val(a,x){
 const [o,b,c]=a;if(o==='v')return +x[b];if(o==='c')return b;if(o==='!')return 1-val(b,x);
 if(o==='m'){
   const q=a.slice(2).map(v=>val(v,x)),s=q.reduce((i,j)=>i+j,0);
   if(b==='고리'||b==='줄')return +q.some((v,i)=>v&&q[i+1===q.length&&b==='고리'?0:i+1]);
   if(b==='홀수'||b==='짝수')return +(s%2===(b==='홀수'?1:0));
   return +(b.startsWith('최소')?s>=+b[2]:s===+b[2])
 }
 let u=val(b,x),v=val(c,x);
 return o==='->'?+(u<=v):o==='^'?u^v:o[0]==='&'?u&v:u|v
}
const ids=n=>Array.from({length:n},(_,i)=>i),pop=w=>{let k=0;while(w){k+=w&1;w>>>=1}return k},
 env=(names,w)=>Object.fromEntries(names.map((v,i)=>[v,(w>>i)&1])),
 table=(a,names)=>ids(1<<names.length).map(w=>val(a,env(names,w))),
 pack=(op,q)=>op+'['+q.join(' ')+']';
function compile(src){
 const {ast,names}=parse(src),raw=table(ast,names),use=names.filter((v,i)=>raw.some((r,w)=>r!==raw[w^(1<<i)])),n=use.length;
 const y=ids(1<<n).map(w=>val(ast,{...env(names,0),...env(use,w)}));
 function emit(kind,q,code){
   let repr=parse(code),out=table(repr.ast,names);
   if(!raw.every((r,i)=>r===out[i]))throw Error('내부 동치 검사 실패');
   return {src,ast,names,raw,use,kind,q,code,edges:[]}
 }
 if(!n)return emit('상수',[],String(y[0]));
 if(n===1){let v=(y[0]?'!':'')+use[0];return emit('단일',[v],v)}
 let choices=[];
 function add(op,q){choices.push({op,q,code:pack(op,q)})}
 if(y.every((r,w)=>r===(pop(w)%2^y[0])))add(y[0]?'짝수':'홀수',use);
 for(const mask of ids(1<<n)){
   let q=use.map((s,i)=>((mask>>i)&1?'!':'')+s);
   let levels=[],ok=true;
   for(let w=0;w<y.length;w++){let p=pop(w^mask);if(levels[p]!==undefined&&levels[p]!==y[w]){ok=false;break}levels[p]=y[w]}
   if(ok){
     const k=levels.indexOf(1);
     if(levels.every((v,i)=>v===+(i>=k)))add('최소'+k,q);
     if(levels.reduce((i,j)=>i+j,0)===1)add('정확'+k,q)
   }
   if(n<3||y[mask]||ids(n).some(i=>y[mask^(1<<i)]))continue;
   const near=ids(n).map(i=>ids(n).filter(j=>j!==i&&y[mask^(1<<i)^(1<<j)]));
   if(near.some(a=>a.length===0||a.length>2))continue;
   let ends=ids(n).filter(i=>near[i].length===1);
   if(ends.length!==0&&ends.length!==2)continue;
   let order=[ends[0]??0];
   while(order.length<n){let a=near[order[order.length-1]].find(i=>!order.includes(i));if(a===undefined)break;order.push(a)}
   if(order.length!==n)continue;
   let op=ends.length?'줄':'고리',args=order.map(i=>q[i]),a=parse(pack(op,args)).ast;
   if(y.every((v,w)=>v===val(a,env(use,w))))add(op,args)
 }
 choices.sort((a,b)=>a.code.length+(a.op==='고리'&&n===3?2:0)-b.code.length-(b.op==='고리'&&n===3?2:0));
 if(choices.length){let c=choices[0];return emit(c.op,c.q,c.code)}
 const edges=[];
 for(let i=0;i<n;i++)for(let j=i+1;j<n;j++)if(y[(1<<i)|(1<<j)])edges.push([i,j])
 if(edges.length&&y.every((v,w)=>v===+edges.some(([i,j])=>(w>>i&1)&&(w>>j&1)))){
    let code='망['+edges.map(([i,j])=>use[i]+' '+use[j]).join(', ')+']'
    if(code.length<=800)return {...emit('망',use,code),edges,layout:layout(n,edges)}
 }
 return emit('원식',use,src)
}
function compare(a,b){
 const x=parse(a),y=parse(b),names=[...new Set([...x.names,...y.names])].sort();
 if(names.length>8)throw Error('두 식을 합쳐 최대 8개 변수까지 비교할 수 있어.');
 const p=table(x.ast,names),q=table(y.ast,names);
 const dif=ids(p.length).filter(i=>p[i]!==q[i]).sort((u,v)=>pop(u)-pop(v));
 return {names,total:p.length,count:dif.length,first:dif[0],left:p[dif[0]],right:q[dif[0]]}
}
// Vertices in convex position. A crossing counts a pair of independent chords.
function layout(n,edges){
 let best=ids(n),min=Infinity,base=0
 function search(path,rest){
   if(!rest.length){
     if(path[1]>path[n-1])return
     const ix=[];path.forEach((v,i)=>ix[v]=i)
     let c=0
     for(let j=0;j<edges.length;j++){
       const [a,b]=edges[j],l=Math.min(ix[a],ix[b]),r=Math.max(ix[a],ix[b])
       for(let k=0;k<j;k++){
         const [x,y]=edges[k]
         if(x===a||x===b||y===a||y===b)continue
         if((ix[x]>l&&ix[x]<r)!==(ix[y]>l&&ix[y]<r))c++
       }
       if(c>=min)return
     }
     if(min===Infinity)base=c
     if(c<min){min=c;best=path}
     return
   }
   for(let i=0;i<rest.length&&min;i++)search([...path,rest[i]],rest.filter((v,j)=>i!==j))
 }
 search([0],ids(n).slice(1))
 return {order:best,base,min}
}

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

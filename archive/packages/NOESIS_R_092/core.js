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

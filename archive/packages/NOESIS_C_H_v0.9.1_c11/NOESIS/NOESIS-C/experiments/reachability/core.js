// 문항 생성과 채점. 브라우저와 Node가 같은 파일을 쓴다. 노드 0=출발, 1=목표.
const N=6,M=6,POOL=[...'가나다라마바사아자차카타파하'];
function rng(str){let h=1779033703^str.length;for(const c of str){h=Math.imul(h^c.codePointAt(0),3432918353);h=h<<13|h>>>19}
 return ()=>{h=h+0x6D2B79F5|0;let t=Math.imul(h^h>>>15,1|h);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}
const pick=(r,a)=>a[Math.floor(r()*a.length)];
function shuffle(r,a){a=a.slice();for(let i=a.length-1;i>0;i--){const j=Math.floor(r()*(i+1));[a[i],a[j]]=[a[j],a[i]]}return a}
function reach(E,s,und){const R=new Map([[s,0]]),q=[s];for(const x of q)for(const [u,v] of E){if(u===x&&!R.has(v)){R.set(v,R.get(x)+1);q.push(v)}if(und&&v===x&&!R.has(u)){R.set(u,R.get(x)+1);q.push(u)}}return R}
const dist=(E,s=0,g=1,und=false)=>reach(E,s,und).get(g)??null;
const key=e=>e[0]+','+e[1];
function valid(E){const K=new Set(E.map(key));return E.length===M&&K.size===M&&!K.has('0,1')&&!K.has('1,0')&&E.every(([u,v])=>u!==v&&!K.has(v+','+u))}
function chainItem(r,d){for(;;){const mid=shuffle(r,[2,3,4,5]).slice(0,d-1),p=[0,...mid,1],E=p.slice(1).map((v,i)=>[p[i],v]);
 while(E.length<M){const [u,v]=shuffle(r,[0,1,2,3,4,5]);E.push([u,v])}
 const F=shuffle(r,E);if(valid(F)&&dist(F)===d)return F}}
// 관계 하나를 뒤집거나 도착지를 옮겨 답을 바꾼 모든 변형. 적힌 위치는 그대로 둔다.
function breaks(E){const out=[];E.forEach(([u,v],i)=>{const c=[[v,u]];for(let w=0;w<N;w++)if(w!==u&&w!==v)c.push([u,w]);for(const e of c){const F=E.slice();F[i]=e;if(valid(F)&&dist(F)===null)out.push(F)}});return out}
function layout(r){const o=shuffle(r,[0,1,2,3,4,5]),t=r()*2*Math.PI,P=[];o.forEach((n,k)=>P[n]=[Math.cos(t+k*Math.PI/3),Math.sin(t+k*Math.PI/3)]);return P}
// 사람이 길을 따라가지 않고도 볼 수 있는 단서 목록 (shortcuts.py와 같은 정의)
function cues(E,P){const o=n=>E.filter(e=>e[0]===n).length,i=n=>E.filter(e=>e[1]===n).length,s1=E.filter(e=>e[0]===0).map(e=>e[1]),g1=E.filter(e=>e[1]===1).map(e=>e[0]),ud=dist(E,0,1,true);
 const first=E.findIndex(e=>e.includes(0)),last=E.map(e=>e.includes(1)).lastIndexOf(true);
 return [o(0)>0,o(0)>1,i(1)>0,i(1)>1,i(0)===0,o(1)===0,ud!==null,ud!==null&&ud<=2,s1.some(x=>g1.includes(x)),(first<0?9:first)<last,E[0][0]===0,E[M-1][1]===1,dist(E,1,0)!==null,reach(E,0).size-1>=3,P[1][0]>P[0][0],E.filter(([u,v])=>P[v][0]>P[u][0]).length>M/2,Math.hypot(P[0][0]-P[1][0],P[0][1]-P[1][1])<1.2].map(Number).join('')}
function dress(r,E,x){return {E,P:layout(r),names:shuffle(r,POOL).slice(0,N),ans:dist(E)!==null,...x}}
const sig=E=>{let best=null;const perm=(a,b=[])=>a.length?a.forEach((x,i)=>perm(a.filter((_,j)=>j!==i),[...b,x])):(()=>{const m=[0,1,...b],s=E.map(([u,v])=>m[u]+','+m[v]).sort().join(' ');if(best===null||s<best)best=s})();perm([2,3,4,5]);return best};
// 구조가 겹치지 않는 참/거짓 문항 묶음
function set(r,used,cell,per){const out=[];for(const d of [2,3,4])for(let k=0;k<per;k++)for(;;){const E=chainItem(r,d),b=breaks(E);if(!b.length)continue;const F=pick(r,b),s=sig(E),t=sig(F);if(used.has(s)||used.has(t))continue;used.add(s);used.add(t);out.push(dress(r,E,{d,cell}),dress(r,F,{d,cell}));break}return out}
function rename(r,it,cell){const p=[0,1,...shuffle(r,[2,3,4,5])];return dress(r,shuffle(r,it.E.map(([u,v])=>[p[u],p[v]])),{d:it.d,cell})}
function matched(r,used,n,cell='짝'){const out=[];while(out.length<2*n){const d=3+out.length/2%2,E=chainItem(r,d),P=layout(r);const c=breaks(E).filter(F=>cues(F,P)===cues(E,P));if(!c.length)continue;const F=pick(r,c),s=sig(E),t=sig(F);if(used.has(s)||used.has(t))continue;used.add(s);used.add(t);
 const id=cell+out.length/2;for(const X of [E,F])out.push({...dress(r,X,{d,cell,pair:id}),P})}return out}
// 서로 통하는 문: 방향이 없으므로 화살표 규칙을 그대로 쓰면 틀리는 문항을 절반 섞는다.
function doors(r,n){const out=[];while(out.length<n){const b=breaks(chainItem(r,pick(r,[2,3,4])));if(!b.length)continue;const E=shuffle(r,pick(r,b));const trap=out.length%2===0,und=dist(E,0,1,true)!==null;if(trap?!und:und)continue;out.push({...dress(r,E,{d:dist(E,0,1,true)||0,cell:'문',trap}),ans:und})}return out}
// 질문 만들기: '있다'는 답이 오면 출발에서 목표까지 이어짐이 확정되는 관계가 좋은 질문이다.
function queries(r,n){const out=[];while(out.length<n){const b=breaks(chainItem(r,pick(r,[3,4])));if(!b.length)continue;const F=shuffle(r,pick(r,b)),A=[...reach(F,0).keys()],B=[...reach(F.map(([u,v])=>[v,u]),1).keys()],good=A.flatMap(u=>B.map(v=>[u,v])).filter(([u,v])=>u!==v&&!(u===0&&v===1));
 if(A.length<2||B.length<2||good.length<2||good.length>8)continue;const G=new Set(good.map(key)),K=new Set(F.map(key)),all=[];for(let u=0;u<N;u++)for(let v=0;v<N;v++)if(u!==v&&!(u===0&&v===1)&&!K.has(u+','+v))all.push([u,v]);
 const bad=all.filter(e=>!G.has(key(e)));out.push({...dress(r,F,{cell:'질문'}),good,options:shuffle(r,[pick(r,good),...shuffle(r,bad).slice(0,3)]),chance:good.length/all.length})}return out}
const mix=(r,a)=>{for(let t=0;t<500;t++){const b=shuffle(r,a);if(b.every((x,i)=>i<3||!(x.ans===b[i-1].ans&&x.ans===b[i-2].ans&&x.ans===b[i-3].ans)))return b}return shuffle(r,a)};
const tag=(a,rep)=>a.map(x=>({...x,rep}));
/* 한 참가자의 전체 일정. 같은 참가자 이름과 조건이면 늘 같은 문항이 나온다. */
function plan(id,cond){const r=rng(id+'|'+cond),used=new Set(),other=cond==='그림'?'문장':'그림';
 const pre=set(r,used,'사전',2),T=set(r,used,'T',2);
 const pa=[],pb=[];for(let i=0;i<pre.length;i+=2)((i/2)%2?pa:pb).push(pre[i],pre[i+1]);
 const test=(tagName,q)=>{const s=T.map(x=>rename(r,x,'S')),n=set(r,used,'N',2),m=matched(r,used,4);return [
   {id:tagName+'검사',kind:'test',items:mix(r,tag([...T,...s,...n,...m],cond))},
   {id:tagName+'직감',kind:'gut',items:mix(r,tag(matched(r,used,4,'직감'),cond))},
   ...(q==='지연'?[{id:tagName+'새 분야',kind:'transfer',domain:'규칙',items:mix(r,tag([...set(r,used,'규칙',1),...matched(r,used,2,'규칙짝')],'규칙'))},{id:tagName+'문',kind:'transfer',domain:'문',items:shuffle(r,tag(doors(r,8),'문'))}]:[]),
   {id:tagName+'질문 만들기',kind:'ask',items:queries(r,3)},{id:tagName+'질문 고르기',kind:'choose',items:queries(r,3)}]};
 const first=r()<.5?[cond,other]:[other,cond];
 return {cond,sessions:[
  {day:0,blocks:[...first.map((rep,i)=>({id:'사전 '+rep,kind:'pre',items:mix(r,tag(i?pa:pb,rep))})),...[1,2,3,4].map(k=>({id:'훈련 '+k,kind:'train',items:mix(r,tag(T,cond))})),...test('당일 ','당일')]},
  {day:7,blocks:test('7일 ','지연')},{day:28,blocks:test('28일 ','지연')}]}}
/* 짧은 판. 같은 일정에서 문항만 덜어내므로 첫 회차에 익힌 문항이 그대로 이어진다.
 * T, S, N은 길이마다 참·거짓 하나씩, 단서 일치 쌍은 모두 남긴다. */
function shorten(ses){const first=ses.day===0;return {...ses,blocks:ses.blocks.filter(b=>!/^훈련 [34]$/.test(b.id)).map(b=>{const n={},take=(k,m)=>(n[k]=(n[k]||0)+1)<=m;
 const items=b.items.filter(x=>b.kind==='test'?x.cell==='짝'||take(x.cell+x.d+x.ans,1):b.kind==='gut'?/[01]$/.test(x.pair):b.kind==='transfer'?(b.domain==='문'?take('문'+x.trap,2):x.cell==='규칙짝'||x.d===2):b.kind==='ask'||b.kind==='choose'?take('질문',2):true);return {...b,items}})}}
if(typeof module!=='undefined')module.exports={plan,shorten,dist,reach,cues,sig,key,breaks};

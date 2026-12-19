/* 방: '모든'과 '어떤'. 이론 {k:줄기들, e:[실물 방들]}.
 * 점선 방의 줄기는 아무나 지켜야 할 규칙(모든). 실선 방은 실제로 있는 누군가 하나이고, 등의 상태를 적는다(어떤). 규칙은 실선 방에도 똑같이 흐른다. */
const B=require('./bit.js'),G=require('./grow.js');
function growRoom(T,L,A){const k=G.grow(T.k,L,A);let e=[];for(const s of T.e){const r=B.flow(k,s);if(r.clash!==null)return null;e.push(r.s)}
 const has=(a,b)=>L.every(x=>a[x]===undefined||b[x]===a[x]); // a의 내용이 b에 다 들어 있다
 e=e.filter((a,i)=>!e.some((b,j)=>i!==j&&has(a,b)&&(!has(b,a)||j<i)));return {k,e}}
const keyRoom=(T,L)=>T?G.key(T.k)+' | '+T.e.map(s=>L.map(x=>s[x]??'?').join('')).sort().join(' '):'모순';
/* 결론 읽기: 모든 S는 P(또는 P 아님) / 어떤 S는 P(또는 P 아님) */
function says(g,q){if(!g)return true;if(q.all){const r=B.flow(g.k,{[q.s]:1});return r.clash!==null||r.s[q.p]===q.v}return g.e.some(s=>s[q.s]===1&&s[q.p]===q.v)}
module.exports={growRoom,keyRoom,says};
if(require.main===module){let bad=0;
 const cubes=L=>Array.from({length:3**L.length},(_,c)=>{const s={};for(const x of L){const t=c%3;c=(c-t)/3;if(t)s[x]=t-1}return s});
 const maskOf=(T,L)=>{const V=Array.from({length:1<<L.length},(_,w)=>G.val(L,w)),okv=V.map(v=>T.k.every(k=>G.ok(k,v))),hit=T.e.map(s=>V.reduce((m,v,i)=>m|(L.every(x=>s[x]===undefined||s[x]===v[x])?1<<i:0),0)),al=okv.reduce((m,o,i)=>m|(o?1<<i:0),0);let r='';for(let S=0;S<1<<V.length;S++)r+=(S&~al)===0&&hit.every(h=>h&S)?1:0;return r};
 const pair=(name,L,list)=>{const A=G.all(L),a=new Map(),b=new Map();let n=0;for(const T of list){n++;const m=maskOf(T,L),k=keyRoom(growRoom(T,L,A),L);if((a.get(m)??k)!==k||(b.get(k)??m)!==m)bad++;a.set(m,k);b.set(k,m)}console.log(`${name}: 이론 ${n}개 · 서로 다른 뜻 ${a.size} · 서로 다른 그림 ${b.size} · 어긋남 ${bad}`)};
 {const L=['a','b'],C=cubes(L),list=[];for(let f=0;f<16;f++){const k=[];for(let w=0;w<4;w++)if(!(f>>w&1))k.push({u:L.filter((_,i)=>w>>i&1),d:L.filter((_,i)=>!(w>>i&1))});for(let m=0;m<512;m++)list.push({k,e:C.filter((_,i)=>m>>i&1)})}pair('성질 2개 전수',L,list)}
 {let z=11;const rnd=()=>{z=z+0x6D2B79F5|0;let t=Math.imul(z^z>>>15,1|z);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296};const L=['a','b','c'],C=cubes(L),A=G.all(L),pk=a=>a[Math.floor(rnd()*a.length)];pair('성질 3개 무작위',L,Array.from({length:40000},()=>({k:Array.from({length:Math.floor(rnd()*4)},()=>pk(A.filter(k=>k.u.length+k.d.length))),e:Array.from({length:Math.floor(rnd()*3)},()=>pk(C))})))}
 // 정언 삼단논법 256가지
 const st=(t,s,p)=>t==='A'?{k:[{u:[s],d:[p]}],e:[]}:t==='E'?{k:[{u:[s,p],d:[]}],e:[]}:{k:[],e:[{[s]:1,[p]:t==='I'?1:0}]},L=['S','M','P'];
 for(const imp of[0,1]){let v=0,tr=0,diff=0;for(const a of'AEIO')for(const b of'AEIO')for(const c of'AEIO')for(let f=0;f<4;f++){const x=f%2?st(a,'P','M'):st(a,'M','P'),y=f>1?st(b,'M','S'):st(b,'S','M'),T={k:[...x.k,...y.k],e:[...x.e,...y.e,...(imp?L.map(l=>({[l]:1})):[])]};
   const r=says(growRoom(T,L),{all:c==='A'||c==='E',s:'S',p:'P',v:+(c==='A'||c==='I')});const z=st(c,'S','P'),m=maskOf(T,L),q=maskOf(z,L);const t=[...m].every((o,i)=>o==='0'||q[i]==='1');v+=r;tr+=t;diff+=r!==t}
  console.log(`삼단논법 256가지${imp?', 세 종류 모두 실제로 있다고 할 때':''}: 빛결이 옳다고 한 것 ${v} · 정답 ${tr} · 다른 판정 ${diff}`);bad+=diff}
 process.exit(bad?1:0)}

const B=require('./bit.js'),G=require('./grow.js');let fail=0;const pc=(a,b)=>(100*a/b).toFixed(1)+'%';
// 검사 1·2. 뜻 하나에 그림 하나인가, 다 자란 그림은 규칙 하나로 모두 읽히는가 (전수)
for(const L of[['a','b','c'],['a','b','c','d']]){const A=G.all(L),n=1<<L.length,N=2**n,seen=new Set();let det=0,got=0,bad=0,states=0,max=0;
 const st=[];for(let c=0;c<3**L.length;c++){let x=c;const s={};for(const l of L){const t=x%3;x=(x-t)/3;if(t)s[l]=t-1}st.push(s)}
 const vs=Array.from({length:n},(_,w)=>G.val(L,w));
 // 줄기마다 허용하는 경우를 비트로
 const M=A.map(k=>vs.reduce((m,v,w)=>m|(G.ok(k,v)?1<<w:0),0)>>>0);
 const SM=st.map(s=>vs.reduce((m,v,w)=>m|(L.every(l=>s[l]===undefined||s[l]===v[l])?1<<w:0),0)>>>0);
 const LM=L.map((l,i)=>vs.reduce((m,v,w)=>m|(v[l]?1<<w:0),0)>>>0),full=(2**n-1)>>>0;
 for(let f=0;f<N;f++){const K=[];A.forEach((k,i)=>{if((f&~M[i])===0&&!K.some(o=>o.u.every(x=>k.u.includes(x))&&o.d.every(x=>k.d.includes(x))))K.push(k)});
  const key=G.key(K);seen.add(key);max=Math.max(max,K.length);
  if(L.length===4&&f%16)continue; // 네 등의 읽기는 16분의 1만
  st.forEach((s,i)=>{const W=f&SM[i];states++;const r=B.flow(K,s);if(!W){det++;got+=r.clash!==null;return}if(r.clash!==null)bad++;L.forEach((l,j)=>{const t=(W&LM[j])===0?0:(W&~LM[j])===0?1:undefined;if(s[l]===undefined&&t!==undefined){det++;got+=r.s[l]===t}if(r.s[l]!==undefined&&r.s[l]!==t)bad++})})}
 console.log(`등 ${L.length}개: 뜻 ${N}가지 → 서로 다른 그림 ${seen.size}가지 · 읽기 ${states}번, 정해지는 것 ${det}개 중 규칙 하나로 ${pc(got,det)}, 틀림 ${bad} · 줄기는 많아야 ${max}개`);fail+=seen.size!==N||got!==det||bad}
// 검사 3. 획 하나를 잘못 옮겼을 때
const L=['a','b','c'],A=G.all(L),W3=f=>Array.from({length:8},(_,w)=>w).filter(w=>f>>w&1).map(w=>G.val(L,w)),mean=K=>K.reduce((m,k)=>m&A3(k),255),A3=k=>{let m=0;for(let w=0;w<8;w++)if(G.ok(k,G.val(L,w)))m|=1<<w;return m};
function slips(K){const r=[];K.forEach((k,i)=>{const put=x=>r.push(K.flatMap((o,j)=>j===i?(x?[x]:[]):[o]));put(null);
 for(const [p,q] of[['u','d'],['d','u']])for(const x of k[p]){const rest=k[p].filter(y=>y!==x);put({[p]:rest,[q]:k[q]});put({[p]:rest,[q]:[...k[q],x]});for(const y of L)if(!k.u.includes(y)&&!k.d.includes(y))put({[p]:[...rest,y],[q]:k[q]})}});return r}
function shape(name,make){let t=0,same=0,miss=0,caught=0;const grown=make===0;for(let f=1;f<255;f++){const K=grown?G.fromWorlds(W3(f),L,A):make(f),k0=G.key(K);for(const S of slips(K)){t++;const m=mean(S),key=G.key(S);if(key===k0){same++;continue}if(grown&&key!==G.key(G.fromWorlds(W3(m),L,A))){caught++;continue}if(m===f)same++;else miss++}}console.log(`${name}: 한 획 실수 ${t}번 · 들통남 ${pc(caught,t)} · 뜻은 그대로 ${pc(same,t)} · 조용히 다른 뜻 ${pc(miss,t)}`);return miss/t}
function least(f){let K=G.fromWorlds(W3(f),L,A);for(let i=0;i<K.length;){const R=K.filter((_,j)=>j!==i);if(mean(R)===f)K=R;else i++}return K}
// 논리식: 뜻마다 가장 짧은 식
const V={a:0b10101010,b:0b11001100,c:0b11110000},best=new Map(),by=[[],[]];for(const v of L){best.set(V[v],[v]);by[1].push(V[v])}
const op={'∧':(x,y)=>x&y,'∨':(x,y)=>x|y,'→':(x,y)=>~x&255|y};for(let n=2;best.size<256&&n<40;n++){by[n]=[];const add=(m,e)=>{if(!best.has(m)){best.set(m,e);by[n].push(m)}};for(const m of by[n-1])add(~m&255,['¬',best.get(m)]);for(let i=1;i<n-1;i++)for(const x of by[i])for(const y of by[n-1-i])for(const o in op)add(op[o](x,y),[o,best.get(x),best.get(y)])}
const ev=e=>e.length===1?V[e[0]]:e[0]==='¬'?~ev(e[1])&255:op[e[0]](ev(e[1]),ev(e[2]));
function es(e){const r=[['¬',e]];if(e.length===1)for(const v of L)v!==e[0]&&r.push([v]);else if(e[0]==='¬'){r.push(e[1]);for(const s of es(e[1]))r.push(['¬',s])}else{for(const o in op)o!==e[0]&&r.push([o,e[1],e[2]]);if(e[0]==='→')r.push(['→',e[2],e[1]]);for(const s of es(e[1]))r.push([e[0],s,e[2]]);for(const s of es(e[2]))r.push([e[0],e[1],s]);
 // 괄호를 옮김
 if(e[2].length===3)r.push([e[2][0],[e[0],e[1],e[2][1]],e[2][2]]);if(e[1].length===3)r.push([e[1][0],e[1][1],[e[0],e[1][2],e[2]]])}return r}
{let t=0,miss=0;for(let f=1;f<255;f++)for(const s of es(best.get(f))){t++;if(ev(s)!==f)miss++}console.log(`논리식(가장 짧은 식): 한 기호 실수 ${t}번 · 들통남 0.0% · 뜻은 그대로 ${pc(t-miss,t)} · 조용히 다른 뜻 ${pc(miss,t)}`)}
shape('뼈대만 그린 빛결',least);shape('다 자란 빛결',0);
// 검사 4. 같은 뜻을 쓰는 방법의 수: "a이면 b"와 같은 식
{const cnt=[0];let lv=[null,new Map()];for(const v of L)lv[1].set(V[v],1);let tot=1;const T=V.a^255|V.b;for(let n=2;n<=8;n++){const m=new Map(),ad=(k,c)=>m.set(k,(m.get(k)||0)+c);for(const[k,c]of lv[n-1])ad(~k&255,c);for(let i=1;i<n-1;i++)for(const[x,c]of lv[i])for(const[y,d]of lv[n-1-i])for(const o in op)ad(op[o](x,y),c*d);lv[n]=m}let s=0;for(let n=1;n<=8;n++)s+=lv[n].get(T)||0;console.log(`"a이면 b"와 뜻이 같은 논리식: 기호 8개 이하로만 ${s}가지 · 다 자란 빛결 ${1}가지`)}
// 검사 5. 값: 다 자라면 얼마나 커지나
{for(const n of[4,6,8]){const Q=[...'abcdefgh'].slice(0,n),K=Q.slice(1).map((x,i)=>({u:[Q[i]],d:[x]}));console.log(`한 줄로 이은 등 ${n}개: 뼈대 줄기 ${n-1} → 다 자라면 ${G.grow(K,Q).length}`)}
 let z=5;const rnd=()=>{z=z+0x6D2B79F5|0;let t=Math.imul(z^z>>>15,1|z);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296};const Q=[...'abcdefg'],AA=G.all(Q),r=[];for(let i=0;i<300;i++){const K=Array.from({length:8},()=>{const p=[...Q].sort(()=>rnd()-.5).slice(0,2+(rnd()<.5)),k=1+Math.floor(rnd()*(p.length-1));return{u:p.slice(0,k),d:p.slice(k)}});r.push(G.grow(K,Q,AA).length)}r.sort((a,b)=>a-b);console.log(`등 7개에 줄기 8개(무작위 300): 다 자라면 가운데값 ${r[150]}, 가장 큰 것 ${r[299]}`)}
process.exit(fail?1:0);

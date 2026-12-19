const B=require('./bit.js');let z=7;const rnd=()=>{z=z+0x6D2B79F5|0;let t=Math.imul(z^z>>>15,1|z);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296},L=[...'abcdef'];
const sh=a=>{a=a.slice();for(let i=a.length-1;i>0;i--){const j=Math.floor(rnd()*(i+1));[a[i],a[j]]=[a[j],a[i]]}return a};
// 1. 표현력: 세 등으로 만들 수 있는 256가지 뜻을 모두 그릴 수 있는가 (지울 경우마다 줄기 하나)
let ok=0;for(let f=0;f<256;f++){const K=[];for(let w=0;w<8;w++)if(!(f>>w&1))K.push({u:['a','b','c'].filter((_,i)=>w>>i&1),d:['a','b','c'].filter((_,i)=>!(w>>i&1))});let g=0;for(let w=0;w<8;w++){const v={a:w&1,b:w>>1&1,c:w>>2&1};if(K.every(({u,d})=>u.some(x=>!v[x])||d.some(x=>v[x])))g|=1<<w}ok+=f===g}console.log('세 등의 뜻 256가지 중 그린 것',ok);
// 2. 바른가: 빛결로 읽은 것이 늘 참인가. 3. 얼마나 다 읽히는가
function test(name,gen,N=20000){let sound=0,seen1=0,seen2=0,det=0,clash=[0,0,0];for(let t=0;t<N;t++){const K=gen(),s={};for(const x of sh(L).slice(0,1+Math.floor(rnd()*2)))s[x]=+(rnd()<.5);const T=B.truth(K,s,L),a=B.flow(K,s),b=B.tryout(K,s);if(!T){clash[0]++;clash[1]+=a.clash!==null;clash[2]+=b.clash!==null;continue}if(a.clash!==null||b.clash!==null)sound++;for(const x in a.s)if(T[x]!==a.s[x])sound++;for(const x in b.s)if(T[x]!==b.s[x])sound++;for(const x in T)if(s[x]===undefined){det++;seen1+=a.s[x]!==undefined;seen2+=b.s[x]!==undefined}}
 console.log(`${name}: 틀리게 읽음 ${sound} · 정해지는 등 ${det}개 중 규칙 하나로 ${(100*seen1/det).toFixed(1)}%, 해 보기까지 ${(100*seen2/det).toFixed(1)}% · 모순 ${clash[0]}개 중 ${(100*clash[1]/clash[0]).toFixed(1)}%, ${(100*clash[2]/clash[0]).toFixed(1)}%`);return sound}
const ch=(a,k)=>sh(a).slice(0,k);let bad=0;
bad+=test('위 하나, 아래 하나',()=>Array.from({length:6},()=>{const [a,b]=ch(L,2);return {u:[a],d:[b]}}));
bad+=test('등 두 개짜리 모두',()=>Array.from({length:6},()=>{const [a,b]=ch(L,2);return [{u:[a],d:[b]},{u:[a,b],d:[]},{u:[],d:[a,b]}][Math.floor(rnd()*3)]}));
bad+=test('아래가 하나 이하',()=>Array.from({length:6},()=>{const a=ch(L,3);return rnd()<.2?{u:a.slice(0,2),d:[]}:{u:a.slice(0,1+(rnd()<.6)),d:[a[2]]}}));
bad+=test('아무 모양',()=>Array.from({length:7},()=>{const a=ch(L,2+Math.floor(rnd()*2)),k=Math.floor(rnd()*(a.length+1));return {u:a.slice(0,k),d:a.slice(k)}}));
if(bad||ok!==256)process.exit(1);

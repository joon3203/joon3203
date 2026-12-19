// 구조 꺼내기 실험의 문항 생성. 전등 다섯 개, 관계 네 개. 관계 [a,b]는 "a가 켜지면 b도 켜진다".
function rng(str){let h=1779033703^str.length;for(const c of str){h=Math.imul(h^c.codePointAt(0),3432918353);h=h<<13|h>>>19}
 return ()=>{h=h+0x6D2B79F5|0;let t=Math.imul(h^h>>>15,1|h);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}
const shuffle=(r,a)=>{a=a.slice();for(let i=a.length-1;i>0;i--){const j=Math.floor(r()*(i+1));[a[i],a[j]]=[a[j],a[i]]}return a},pick=(r,a)=>a[Math.floor(r()*a.length)];
const POOL=[...'가나다라마바사아자차카타파하'];
// 네 문장은 논리적으로 같다. 직접형은 화살표와 말의 순서가 같고, 변환형은 부정이나 방향을 풀어야 한다.
const SAY={직접:(a,b)=>`${a}가 켜지면 ${b}도 켜진다`,만:(a,b)=>`${b}가 켜져 있을 때만 ${a}가 켜진다`,부정:(a,b)=>`${b}가 꺼져 있으면 ${a}도 꺼져 있다`,없다:(a,b)=>`${a}는 켜졌는데 ${b}는 꺼진 경우는 없다`};
const HARD=['만','부정','없다'];
function reach(E,s){const R=new Set([s]);for(let k=1;k;){k=0;for(const [u,v] of E)if(R.has(u)&&!R.has(v)){R.add(v);k=1}}return R}
// 아는 것: 전등 s의 상태(1 켜짐, 0 꺼짐). 묻는 것: 전등 g. 답: 1 켜짐, 0 꺼짐, 2 알 수 없음
function solve(E,s,on,g){if(on)return reach(E,s).has(g)?1:2;return reach(E,g).has(s)?0:2}
// 네 추론: 앞으로(켜짐), 거꾸로 부정(꺼짐), 결과만 앎(모름), 원인만 부정(모름). 길이 2 사슬이 늘 들어 있다.
const KINDS={앞으로:[0,1,2],거꾸로:[2,0,0],결과만:[2,1,0],원인부정:[0,0,2]};
function base(r,kind){for(;;){const E=[[0,1],[1,2]];while(E.length<4){const [u,v]=shuffle(r,[0,1,2,3,4]);if((u>2||v>2)&&!E.some(e=>e[0]===u&&e[1]===v||e[0]===v&&e[1]===u))E.push([u,v])}
 const [s,on,g]=KINDS[kind];if(solve(E,0,1,2)!==1||reach(E,2).has(0))continue;return {E:shuffle(r,E),s,on,g,ans:solve(E,s,on,g),kind,names:shuffle(r,POOL).slice(0,5)}}}
const layout=r=>{const o=shuffle(r,[0,1,2,3,4]),t=r()*6.283,P=[];o.forEach((n,k)=>P[n]=[Math.cos(t+k*1.2566),Math.sin(t+k*1.2566)]);return P};
function plan(id){const r=rng('compile|'+id),K=Object.keys(KINDS);
 const whole=[...K.flatMap(k=>['직접','변환'].map(f=>{const x=base(r,k),h=shuffle(r,[...HARD,pick(r,HARD)]);return {...x,task:'문장',form:f,say:x.E.map((_,i)=>f==='직접'?'직접':h[i])}})),...K.flatMap(k=>[0,1].map(()=>({...base(r,k),task:'그림',form:'그림',P:layout(r)})))];
 const one=Object.keys(SAY).flatMap(f=>[0,1].map(i=>{const names=shuffle(r,POOL).slice(0,2);return {task:'번역',form:f==='직접'?'직접':'변환',say:[f],E:[[0,1]],names,flip:i,ans:1}}));
 return [{id:'문장 하나',items:shuffle(r,one)},{id:'섞인 문제 1',items:shuffle(r,whole.filter((_,i)=>i%2===(i>>1)%2))},{id:'섞인 문제 2',items:shuffle(r,whole.filter((_,i)=>i%2!==(i>>1)%2))}]}
if(typeof module!=='undefined')module.exports={plan,SAY,solve};

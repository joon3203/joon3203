/* 결 0.9.1-g1 — 지우고, 가르고, 묻는다.
 * 뜻의 바탕은 '경우'의 모음 하나뿐이다.
 *   말      : 맞지 않는 경우를 지운다          비 → 우산
 *   움직임  : 경우를 다음 경우로 보낸다        불' = !불
 *   물음    : 왼쪽을 알면 오른쪽이 정해지나    비 ? 우산
 *   묶음    : 식에 이름을 붙인다               외출 : !비 | 우산
 *   닮음    : 이름만 바꿔 같은 모양인가        (a → b) ≈ (비 → 우산)            */
'use strict';
const Gyeol=(()=>{
const ID='[A-Za-z가-힣_][A-Za-z가-힣_0-9]*',isName=s=>new RegExp('^'+ID+'$').test(s);
const bat=w=>{const c=w.charCodeAt(w.length-1)-0xAC00;return c>=0&&c<11172&&c%28>0};
const err=(m)=>{throw Error(m)};
/* ---------- 말 → 식. 조사는 받침 규칙으로만 뗀다 ---------- */
function strip(w,withB,without){ // 받침이 있으면 withB, 없으면 without 조사
 if(w.endsWith(withB)){const s=w.slice(0,-withB.length);if(s&&bat(s))return s}
 if(w.endsWith(without)){const s=w.slice(0,-without.length);if(s&&!bat(s))return s}return null}
function lit(s){s=s.trim().replace(/[.。]$/,'');let m;
 if(m=s.match(/^(\S+) (?:아님|아니다|아닌|없음|없다|안 됨|안 된다)$/)){const n=strip(m[1],'이','가')||m[1];return isName(n)?'!'+n:null}
 if(m=s.match(/^(\S+?)(?:이다|임)$/)){if(isName(m[1])&&bat(m[1]))return m[1]}
 return isName(s)?s:null}
function speak(line){const s=line.trim().replace(/\s+/g,' ').replace(/[.。]$/,'');let m,a,b;const ok=(x,y,f)=>x&&y?f(x,y):null;
 if(/ /.test(s)&&(a=lit(s)))return a;
 if(m=s.match(/^(\S+) 때만 (.+)$/)){a=m[1].endsWith('일')?(w=>isName(w)?w:null)(m[1].slice(0,-1)):null;return ok(a,lit(m[2]),(x,y)=>`${y} → ${x}`)}
 if(m=s.match(/^(\S+) 아닐 때만 (.+)$/))return ok(strip(m[1],'이','가')||m[1],lit(m[2]),(x,y)=>`${y} → !${x}`);
 if(m=s.match(/^(\S+) 없이는? (.+)$/))return ok(isName(m[1])&&m[1],lit(m[2]),(x,y)=>y[0]==='!'?`${y.slice(1)} → ${x}`:`!${x} → ${y}`);
 if(m=s.match(/^(\S+)인데 (.+) 경우는 없(?:다|음)$/)){b=lit(m[2].replace(/인$/,''));return ok(isName(m[1])&&m[1],b,(x,y)=>`${x} → ${y[0]==='!'?y.slice(1):'!'+y}`)}
 if(m=s.match(/^(\S+) 아니면 (.+)$/))return ok(strip(m[1],'이','가')||m[1],lit(m[2]),(x,y)=>`!${x} → ${y}`);
 if(m=s.match(/^(\S+) (\S+) (?:함께|같이) (?:안 됨|안 된다|못 함|못 한다)$/))return ok(strip(m[1],'과','와'),strip(m[2],'은','는')||strip(m[2],'이','가')||m[2],(x,y)=>`${x} × ${y}`);
 if(m=s.match(/^(\S+) (\S+) 늘 같(?:음|다)$/))return ok(strip(m[1],'과','와'),strip(m[2],'은','는')||m[2],(x,y)=>`${x} = ${y}`);
 if(m=s.match(/^(.+) 또는 (.+)$/))return ok(lit(m[1]),lit(m[2]),(x,y)=>`${x} | ${y}`);
 if(m=s.match(/^(.+) 그리고 (.+)$/))return ok(lit(m[1]),lit(m[2]),(x,y)=>`${x} & ${y}`);
 if(m=s.match(/^(\S+) (.+)$/)){a=strip(m[1],'이면','면');return ok(a,lit(m[2]),(x,y)=>`${x} → ${y}`)}
 return null}
/* ---------- 식 읽기. 묶는 힘: ' ! & | × → = (뒤로 갈수록 느슨) ---------- */
const RANK={'=':1,'→':2,'×':3,'|':4,'&':5};
const norm=s=>s.replace(/<->|↔|≡/g,'=').replace(/->|⇒/g,'→').replace(/¬|~/g,'!').replace(/∧/g,'&').replace(/∨/g,'|').replace(/[’′]/g,"'");
function parse(src){const s=norm(src),re=new RegExp(`\\s+|\\d+\\+?(?=\\()|[01](?![0-9(])|[=→×|&!()',*]|${ID}`,'y');const T=[];let p=0;
 while(p<s.length){re.lastIndex=p;const m=re.exec(s);if(!m)err(`'${s[p]}'에서 읽기를 멈췄다`);p=re.lastIndex;if(m[0].trim())T.push(m[0])}
 let i=0;const need=x=>{if(T[i++]!==x)err(`${x} 가 있어야 한다`)};
 function atom(){const t=T[i++];let a;if(t===undefined)err('식이 중간에 끝났다');
  if(t==='!')return ['!',atom()];
  if(t==='('){a=expr(1);need(')')}
  else if(/^\d+\+?$/.test(t)&&T[i]==='('){i++;const L=[expr(1)];while(T[i]===','){i++;L.push(expr(1))}need(')');a=['#',t,...L]}
  else if(t==='0'||t==='1')a=['c',+t];
  else if(isName(t))a=['v',t];else err(`'${t}' 앞에 이름이 있어야 한다`);
  while(T[i]==="'"){i++;a=["'",a]}
  if(T[i]==='*'){i++;a=['*',a]}return a}
 function expr(min){let l=atom();while(RANK[T[i]]>=min){const o=T[i++];l=[o,l,expr(RANK[o]+(o==='→'?0:1))]}return l}
 const a=expr(1);if(i<T.length)err(`'${T[i]}' 앞에서 식이 끝났다`);return a}
const kids=a=>a.slice(1).filter(Array.isArray);
const names=(a,S=new Set())=>{if(a[0]==='v')S.add(a[1]);else kids(a).forEach(k=>names(k,S));return S};
const has=(a,o)=>a[0]===o||kids(a).some(k=>has(k,o));
function show(a,min=0){const o=a[0];if(o==='c'||o==='v')return String(a[1]);if(o==='!'){const s=show(a[1],9);return '!'+s}
 if(o==="'"||o==='*'){const k=a[1],s=show(k,9);return (k[0]==='!'?`(${s})`:s)+o}if(o==='#')return a[1]+'('+a.slice(2).map(x=>show(x)).join(', ')+')';
 const r=RANK[o],s=show(a[1],o==='→'?r+1:r)+` ${o} `+show(a[2],o==='→'?r:r+1);return r<min?`(${s})`:s}
/* ---------- 식 → 말 ---------- */
const litSay=a=>a[0]==='v'?a[1]:a[0]==='!'&&a[1][0]==='v'?a[1][1]+' 아님':null;
function say(a){const [o,l,r]=a,x=l&&Array.isArray(l)&&litSay(l),y=r&&litSay(r);const one=litSay(a);if(one)return one;if(!x||!y)return null;const X=l[0]==='v'?l[1]:null,Y=r[0]==='v'?r[1]:null;
 if(o==='→')return X?`${X}${bat(X)?'이면':'면'} ${y}`:`${l[1][1]} 아니면 ${y}`;
 if(o==='|')return `${x} 또는 ${y}`;if(o==='&')return `${x} 그리고 ${y}`;
 if(X&&Y&&o==='×')return `${X}${bat(X)?'과':'와'} ${Y}${bat(Y)?'은':'는'} 함께 안 됨`;
 if(X&&Y&&o==='=')return `${X}${bat(X)?'과':'와'} ${Y}${bat(Y)?'은':'는'} 늘 같음`;return null}
/* ---------- 글 전체 읽기 ---------- */
function read(text){const L=[],defs=new Map(),steps=new Map();
 text.split(/\r?\n/).forEach((raw,k)=>{const s=norm(raw.split('#')[0]).trim();if(!s)return;const d={n:k+1,src:raw.split('#')[0].trim()};let m;try{
  if(m=s.match(new RegExp(`^(${ID})\\s*:\\s*(.+)$`))){d.kind='묶음';d.name=m[1];d.a=parse(m[2]);if(defs.has(m[1]))err('이미 묶은 이름이다');defs.set(m[1],d)}
  else if(s.includes('≈')){d.kind='닮음';const p=s.split('≈');if(p.length!==2)err('≈ 는 한 번만 쓴다');d.ab=p.map(parse)}
  else if(s.includes('?')){d.kind='물음';const p=s.split('?');if(p.length!==2||!p[1].trim())err('물음은 아는 것 ? 묻는 것');const cut=t=>{const o=[];let z=0,b='';for(const c of t){if(c==='(')z++;if(c===')')z--;if(c===','&&!z){o.push(b);b=''}else b+=c}if(b.trim())o.push(b);return o.map(parse)};d.know=cut(p[0]);d.ask=cut(p[1])}
  else if((m=s.match(new RegExp(`^(${ID})'\\s*=\\s*(.+)$`)))&&!/^.*'/.test(m[2])){d.kind='움직임';d.name=m[1];d.a=parse(m[2]);if(steps.has(m[1]))err('움직임은 이름마다 하나다');steps.set(m[1],d)}
  else{d.kind='말';const t=speak(s);d.heard=t;d.a=parse(t||s)}
 }catch(e){d.kind='오류';d.msg=e.message}L.push(d)});
 const open=(a,trail)=>{if(a[0]==='v'&&defs.has(a[1])){if(trail.includes(a[1]))err(`${a[1]}의 묶음이 자기를 품는다`);return open(defs.get(a[1]).a,[...trail,a[1]])}return a.map(x=>Array.isArray(x)?open(x,trail):x)};
 for(const d of L)if(d.kind!=='오류')try{if(d.kind==='움직임'&&defs.has(d.name))err('묶은 이름은 스스로 움직이지 않는다');if(d.a)d.x=open(d.a,d.kind==='묶음'?[d.name]:[]);if(d.ab)d.xy=d.ab.map(a=>open(a,[]));if(d.know){d.xk=d.know.map(a=>open(a,[]));d.xa=d.ask.map(a=>open(a,[]))}
   if((d.kind==='말'&&has(d.x,'*'))||(d.xk&&d.xk.some(a=>has(a,'*')))||(d.xa&&d.xa.some(a=>a[0]!=='*'&&has(a,'*'))))err('* 는 물음의 오른쪽 끝에만 쓴다')}catch(e){d.kind='오류';d.msg=e.message}
 return L}
/* ---------- 경우 ---------- */
const pop=w=>{let k=0;for(;w;w&=w-1)k++;return k};
function world(L){const S=new Set();for(const d of L){if(d.kind==='오류'||d.kind==='닮음')continue;if(d.kind==='움직임')S.add(d.name);[d.x,...(d.xk||[]),...(d.xa||[])].filter(Boolean).forEach(a=>names(a,S))}
 const N=[...S].sort((a,b)=>a<b?-1:1);if(N.length>8)err('이름은 한 번에 8개까지 다룬다');const all=1<<N.length,ix=Object.fromEntries(N.map((n,i)=>[n,i])),st=L.filter(d=>d.kind==='움직임');const nx=new Array(all);
 const val=(a,w)=>{const [o,p,q]=a;switch(o){case 'c':return p;case 'v':return w>>ix[p]&1;case '!':return 1-val(p,w);case '&':return val(p,w)&val(q,w);case '|':return val(p,w)|val(q,w);case '×':return 1-(val(p,w)&val(q,w));case '→':return val(p,w)<=val(q,w)?1:0;case '=':return val(p,w)===val(q,w)?1:0;case "'":return val(p,nx[w]);
   case '#':{const k=a.slice(2).reduce((s,x)=>s+val(x,w),0);return +(p.endsWith('+')?k>=parseInt(p):k===+p)}}err('모르는 식')};
 for(let w=0;w<all;w++){let v=w;for(const d of st){const i=ix[d.name];v=v&~(1<<i)|val(d.x,w)<<i}nx[w]=v}
 const cuts=L.filter(d=>d.kind==='말'),truth=cuts.map(d=>Array.from({length:all},(_,w)=>val(d.x,w)));const W=[...Array(all).keys()];
 return {N,all,nx,val,cuts,truth,left:W.filter(w=>truth.every(t=>t[w])),show:w=>N.map((n,i)=>[n,w>>i&1])}}
function subset(n,ok){for(let k=0;k<=n;k++)for(let m=0;m<1<<n;m++)if(pop(m)===k&&ok(m))return m;return null}
/* 물음에 답하기: 왼쪽이 같은 경우끼리 오른쪽도 같은가 */
function ask(G,d){const {N,left,val,nx,truth,cuts,all}=G;if(!left.length){const m=subset(cuts.length,q=>![...Array(all).keys()].some(w=>truth.every((t,i)=>!(q>>i&1)||t[w])));return {verdict:'부딪힘',because:cuts.filter((_,i)=>m>>i&1).map(c=>c.n)}}
 const memo=new Map(),star=(a,w)=>{let s='',x=w;for(let i=0;i<=all;i++){s+=val(a,x);x=nx[x]}return s};
 const sig=w=>{if(!memo.has(w))memo.set(w,d.xa.map(a=>a[0]==='*'?star(a[1],w):String(val(a,w))).join('/'));return memo.get(w)},kn=w=>d.xk.map(a=>val(a,w)).join('');
 const settled=(C,extra=0)=>{const M=new Map();for(const w of C){const k=kn(w)+','+(w&extra),s=sig(w);if(!M.has(k))M.set(k,s);else if(M.get(k)!==s)return false}return true};
 const out={groups:[...new Set(left.map(sig))],sig,kn};
 if(settled(left)){const one=out.groups.length===1&&!/[/]/.test(out.groups[0])&&out.groups[0].length===1;out.verdict=one?(out.groups[0]==='1'?'늘 그렇다':'늘 아니다'):'정해진다';
  if(cuts.length<=10){const m=subset(cuts.length,q=>{const C=[...Array(all).keys()].filter(w=>truth.every((t,i)=>!(q>>i&1)||t[w]));return one?C.every(w=>sig(w)===out.groups[0]):settled(C)});out.because=cuts.filter((_,i)=>m>>i&1).map(c=>c.n)}return out}
 let best=null;for(const a of left)for(const b of left)if(a<b&&kn(a)===kn(b)&&sig(a)!==sig(b)&&(!best||pop(a^b)<best[2]))best=[a,b,pop(a^b)];
 out.verdict='갈린다';out.pair=best.slice(0,2);const s=best.slice(0,2).map(sig);
 if(d.xa.length===1&&d.xa[0][0]==='*'){let i=0;while(s[0][i]===s[1][i])i++;out.first=i;out.pairSig=s.map(x=>x.slice(0,i+1))}else out.pairSig=s;
 out.next=[];for(let m=1;m<1<<N.length;m++)if(settled(left,m))out.next.push(m);const k=Math.min(...out.next.map(pop));out.next=out.next.filter(m=>pop(m)===k).map(m=>N.filter((_,i)=>m>>i&1));out.settles=E=>settled(left,N.reduce((m,n,i)=>m|(E.includes(n)?1<<i:0),0));return out}
/* 이름만 바꿔 같은 모양인가 */
function alike([a,b]){const A=[...names(a)].sort(),B=[...names(b)].sort();if(A.length!==B.length)return {verdict:'수가 다르다',count:0};if(A.length>7)err('닮음은 이름 7개까지');if(has(a,"'")||has(b,"'"))err('닮음에는 움직임을 쓰지 않는다');
 const ev=(x,e)=>{const [o,p,q]=x;return o==='c'?p:o==='v'?e[p]:o==='!'?1-ev(p,e):o==='&'?ev(p,e)&ev(q,e):o==='|'?ev(p,e)|ev(q,e):o==='×'?1-(ev(p,e)&ev(q,e)):o==='→'?+(ev(p,e)<=ev(q,e)):o==='='?+(ev(p,e)===ev(q,e)):(k=>+(p.endsWith('+')?k>=parseInt(p):k===+p))(x.slice(2).reduce((s,y)=>s+ev(y,e),0))};
 let count=0,best=1e9,map=null,bad=null,total=0;const go=(p,r)=>{if(r.length){r.forEach((x,i)=>go([...p,x],r.filter((_,j)=>j!==i)));return}total++;let d=0,f=null;for(let w=0;w<1<<A.length;w++){const e={},g={};A.forEach((n,i)=>{e[n]=w>>i&1;g[p[i]]=w>>i&1});if(ev(a,e)!==ev(b,g)){d++;f=f||[e,g]}}if(!d)count++;if(d<best){best=d;map=A.map((n,i)=>[n,p[i]]);bad=f}};go([],B);
 return {verdict:count?'닮았다':'다르다',count,total,map,off:best,bad}}
function run(text){const L=read(text),G=world(L);for(const d of L)try{if(d.kind==='물음')d.out=ask(G,d);if(d.kind==='닮음')d.out=alike(d.xy);if(d.kind==='말'){d.sign=show(d.a);d.say=say(d.a);const i=G.cuts.indexOf(d);d.cut=G.truth[i].filter(x=>!x).length}}catch(e){d.kind='오류';d.msg=e.message}return {L,G}}
return {run,parse,show,say,speak,read,world,norm}})();
if(typeof module!=='undefined')module.exports=Gyeol;

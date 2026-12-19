// 결의 검증. 사용: node verify.js <noesis_091.js>
const G=require('./gyeol.js'),R=require(require('path').resolve(process.argv[2]));let z=20261216;const rnd=()=>{z=z+0x6D2B79F5|0;let t=Math.imul(z^z>>>15,1|z);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296},pick=a=>a[Math.floor(rnd()*a.length)];
const V=['불','고정','문'];
// 같은 뜻의 두 표기를 함께 만든다: [결, v0.9.1]
function ex(d){if(!d||rnd()<.2){const v=pick(V);return [v,v]}const k=pick(['!','&','|','→','=','×','#']);const a=ex(d-1),b=ex(d-1),c=ex(d-1);
 return {'!':[`!(${a[0]})`,`!(${a[1]})`],'&':[`(${a[0]}) & (${b[0]})`,`(${a[1]}) & (${b[1]})`],'|':[`(${a[0]}) | (${b[0]})`,`(${a[1]}) | (${b[1]})`],'→':[`(${a[0]}) → (${b[0]})`,`(${a[1]}) → (${b[1]})`],'=':[`(${a[0]}) = (${b[0]})`,`!((${a[1]}) ^ (${b[1]}))`],'×':[`(${a[0]}) × (${b[0]})`,`!((${a[1]}) & (${b[1]}))`],'#':[`2+(${a[0]}, ${b[0]}, ${c[0]})`,`최소2[(${a[1]}) (${b[1]}) (${c[1]})]`]}[k]}
const C={},no=(k,ok,msg)=>{C[k]=C[k]||[0,0];C[k][0]++;if(!ok){if(C[k][1]++<2)console.log('불일치',k,msg)}};
for(let t=0;t<4000;t++){const cuts=Array.from({length:Math.floor(rnd()*4)},()=>ex(2)),steps=V.filter(()=>rnd()<.6).map(v=>[v,ex(2)]),p=ex(2),q=ex(2),k=ex(1),o=ex(2),h=pick([0,1,2,'*']);
 const g=[...cuts.map(c=>c[0]),...steps.map(([v,e])=>`${v}' = ${e[0]}`),`? ${p[0]}`,`? (${p[0]}) = (${q[0]})`,h==='*'?`${k[0]} ? (${o[0]})*`:`${k[0]} ? `+Array.from({length:h+1},(_,i)=>`(${o[0]})`+"'".repeat(i)).join(', ')].join('\n');
 const n=[...cuts.map(c=>'가정 '+c[1]),...steps.map(([v,e])=>`다음 ${v} = ${e[1]}`),'판정 '+p[1],`비교 ${p[1]} ≡ ${q[1]}`,`보존 ${h==='*'?'끝':h} ${k[1]} / ${o[1]}`].join('\n');
 const a=G.run(g).L.filter(d=>d.kind==='물음'||d.kind==='오류'),b=R.runScript(n);if(a.some(d=>d.kind==='오류')){no('읽기',false,g+JSON.stringify(a.map(x=>x.msg)));continue}
 const m1={'늘 그렇다':'필연','늘 아니다':'반박','갈린다':'미정','부딪힘':'전제 모순'},m2={'늘 그렇다':'동치','늘 아니다':'다름','갈린다':'다름','부딪힘':'전제 모순'};
 no('판정 = ? 식',m1[a[0].out.verdict]===b[0].verdict,g);no('비교 = ? 식 = 식',m2[a[1].out.verdict]===b[1].verdict,g);
 const v=a[2].out.verdict,w=b[2].verdict;no('보존 = 아는 것 ? 묻는 것',v==='부딪힘'?w==='전제 모순':v==='갈린다'?w==='정보 손실':w==='충분',g+'\n'+v+w);
 if(v==='갈린다'){no('더 물을 것의 개수',a[2].out.next[0].length===b[2].add.length,g)}
 if(['늘 그렇다','늘 아니다','부딪힘'].includes(a[0].out.verdict))no('필요한 말의 개수',a[0].out.because.length===b[0].reason.length,g)}
// 말 → 기호 → 말 → 기호
const nm=['비','우산','불','문','의도','우연','합격','아이','일'];const lit=()=>rnd()<.5?pick(nm):'!'+pick(nm);
for(let t=0;t<6000;t++){let a=lit(),b=lit();const o=pick(['→','|','&','×','=']);if(o==='×'||o==='=')[a,b]=[pick(nm),pick(nm)];if(a.replace('!','')===b.replace('!',''))continue;const s=`${a} ${o} ${b}`,w=G.say(G.parse(s));if(!w){no('왕복',false,s);continue}const back=G.speak(w);const A=G.run(s),B=G.run(back||w);no('기호→말→기호: 같은 경우를 지움',!!back&&A.G.left.join()===B.G.left.join(),s+' / '+w+' / '+back)}
for(const [a,b] of [['비','우산'],['불','문'],['의도','합격'],['아이','일']]){const J=w=>{const c=(w.charCodeAt(w.length-1)-0xAC00)%28>0;return c},base=G.run(`${a} → ${b}`).G.left.join();for(const s of [`${a}${J(a)?'이면':'면'} ${b}`,`${b}일 때만 ${a}`,`${b} 없이는 ${a} 안 됨`,`${a}인데 ${b} 아닌 경우는 없다`,`${b}${J(b)?'이':'가'} 아니면 ${a} 아니다`])no('다섯 가지 말, 한 뜻',G.run(s).G.left.join()===base,s+' '+G.speak(s))}
for(const n of nm)for(const s of ['아님','아니다'])no('한 낱말 부정',G.run(`${n} ${s}`).G.left.join()===G.run('!'+n).G.left.join(),n+s);
const H=require('fs').readFileSync(__dirname+'/shell.html','utf8'),EX=eval(H.match(/const EX=(\[[\s\S]*?\]\]);/)?.[1]||H.match(/EX=(\[\[[\s\S]*?\]\]);/)[1]);for(const [n,t] of EX)no('화면 예시가 모두 읽힘',G.run(t).L.every(d=>d.kind!=='오류'),n);
console.log(Object.entries(C).map(([k,[n,f]])=>`${k}: ${n}건 중 불일치 ${f}`).join('\n'));if(Object.values(C).some(x=>x[1]))process.exit(1);

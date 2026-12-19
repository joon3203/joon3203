const B=require('./bit.js'),G=require('./grow.js'),{P,LESSONS}=require('./lecture.js');let bad=0,n=0;const no=(...a)=>{bad++;console.log('틀림',...a)};
LESSONS.forEach((l,i)=>l.steps.forEach((s,j)=>{if(!s.p)return;const p=P[s.p],L=Object.keys(p.at),T=B.truth(p.k,s.s||{},L);n++;
 if(s.q){const a=T[s.q.x];if((a===undefined?2:a)!==s.q.a)no(i+1,j+1,'답',a)}
 const r=B.flow(p.k,s.s||{});if(r.clash!==null&&!(s.p==='trip'&&s.s.c===0))no(i+1,j+1,'부딪힘');
 if(s.p==='trip'&&s.s&&s.s.c===0&&(T!==null||r.clash===null))no('해 보기가 부딪히지 않음')}));
const grown=p=>{const L=Object.keys(p.at);return G.key(G.grow(p.k,L))===G.key(p.k)};
for(const[k,w]of[['trip',0],['tripN',0],['tripG',1],['line',0],['lineG',1],['lineX',0]])if(grown(P[k])!==!!w)no(k,'다 자람',grown(P[k]));
if(G.key(G.grow(P.trip.k,['a','b','c']))!==G.key(P.tripG.k))no('trip이 자라면 tripG');
if(B.flow(P.trip.k,{}).s.c!==undefined||B.flow(P.tripG.k,{}).s.c!==1)no('도착');
// 1강의 두 읽기가 예약 안 한 회원에서 갈리나
const a=B.truth(P.one.k,{m:1,r:0},[...'msre']).e,b=B.truth(P.two.k,{m:1,r:0},[...'msre']).e;if(a!==1||b!==undefined)no('1강',a,b);
// 9강: 실선 방의 줄기는 점선 방 줄기의 복사여야 한다
for(const k of['syl','trap']){const c=P[k].k.filter(t=>t.c).map(t=>G.key([{u:t.u.map(x=>x[0]),d:t.d.map(x=>x[0])}])).join(),o=P[k].k.filter(t=>!t.c).map(t=>G.key([t])).join();if(c!==o)no(k,'복사')}
console.log(`강의의 그림 ${n}장 검사 · 틀린 것 ${bad}`);process.exit(bad?1:0);

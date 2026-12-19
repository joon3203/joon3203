const N=require('./noesis'),C=require('./ref/items'),G=require('./ref/grow'),B=require('./ref/bit'),A=require('node:assert/strict'),fs=require('fs')
const run=N.runScript
let total=0,und=0,omit=0,bank=[]
for(let i=0;i<10;i++)for(const cond of ['문장','그림']){
 const p=C.plan('점검'+i,cond)
 for(const s of p.sessions)for(const b of s.blocks){
  if(['ask','choose'].includes(b.kind))continue
  const pairs=new Map()
  for(const x of b.items){
   const u=x.rep==='문',a=[...'가나다라마바']
   const r=run(x.E.map(([j,k])=>'길 '+a[j]+(u?' — ':' → ')+a[k]).join('\n')+'\n도달 가 → 나')[0]
   A.equal(r.item.정답,x.ans);A.equal(r.item.단계,C.dist(x.E,0,1,u))
   A.deepEqual(r.reachable.slice().sort(),[...C.reach(x.E,0,u).keys()].map(j=>a[j]).sort())
   if(x.ans)for(let j=1;j<r.path.length;j++)A.ok(x.E.some(([v,w])=>a[v]===r.path[j-1]&&a[w]===r.path[j]||u&&a[w]===r.path[j-1]&&a[v]===r.path[j]))
   total++;und+=+u
   x.E.forEach(([v,w],j)=>{
    const actual=r.ignored.some(({edge:[f,t]})=>f===a[v]&&t===a[w])
    A.equal(actual,(C.dist(x.E.filter((_,k)=>k!==j),0,1,u)!==null)===x.ans);omit++
   })
   if(x.pair!==undefined&&!u){
    const id=[i,cond,s.day,b.id,x.pair].join('-')
    if(!pairs.has(id))pairs.set(id,[])
    pairs.get(id).push({...r.item,관계:x.E,출발:0,목표:1,짝:id,단서:C.cues(x.E,x.P),배치:x.P})
   }
  }
  for(const pair of pairs.values()){
    A.equal(pair.length,2);A.notEqual(pair[0].정답,pair[1].정답);A.equal(pair[0].단서,pair[1].단서)
    if(bank.length<40)bank.push(...pair)
  }
 }
}
fs.writeFileSync('C_pairs.json',JSON.stringify(bank,null,2))
console.log({total,und,omit,exported:bank.length/2})
const L=[...'abc'],V=Array.from({length:8},(_,i)=>G.val(L,i)),seen=new Set()
for(let mask=0;mask<256;mask++){
 const W=V.filter((_,w)=>mask>>w&1),expr=W.map(v=>'('+L.map(x=>(v[x]?'':'!')+x).join('&')+')').join('|')||'0'
 const out=N.grow(expr),K=G.fromWorlds(W,L)
 A.equal(out.size,K.length);A.equal(N.grow(out.verdict).warning,null);seen.add(out.verdict)
 const tok=out.verdict.split(' & ').map(s=>s.replace(/[()]/g,'').split(' | ').sort().join(',')).sort()
 A.deepEqual(tok,K.length?K.map(({u,d})=>u.map(x=>'!'+x).concat(d).sort().join(',')||'0').sort():['1'])
 for(let n=0;n<27;n++){
  let s={};L.forEach((x,i)=>{let t=Math.floor(n/3**i)%3;if(t)s[x]=t-1})
  let r=B.flow(K,s);A.deepEqual(r.clash===null?r.s:null,B.truth(K,s,L))
 }
}
A.equal(seen.size,256);console.log('PASS 256 canonical forms and 6912 partial observations')
for(let s of ['나일 때만 가','나가 아니면 가도 아니다','가인데 나가 아닌 경우는 없다','가면 나','나 없이는 가 안 됨','가인데 나 아닌 경우는 없다','나가 아니면 가 아니다']){
 let r=run('문장 '+s+' = 나 → 가')[0];A.equal(r.structure,'가 -> 나');A.equal(r.verdict,'다름')
}
const doc=fs.readFileSync('cue_matched.noe','utf8'),data=run(doc)
A.deepEqual(data,run(doc))
for(const [ix,r] of data.entries())for(const pair of r.pairs){
 let code=pair.witnesses.map(({input:w,history:h})=>{
 A.equal(h,String((w.출가&w.가목)|(w.출나&w.나목)))
 return ''+(w.출가|w.출나)+(w.가목|w.나목)+(ix?w.가목:'')
 })
 A.equal(code[0],code[1]);A.equal(code[0],pair.summary);A.notEqual(...pair.witnesses.map(w=>w.history))
}
A.ok(run('가정 합격\n판정 합겻')[0].warnings.includes('합겻'))
A.equal(run('다음 a = b\na ? @끝 a')[0].first,1)
A.equal(run('순서 b a\n? a → b')[0].names.join(''),'ba')
A.equal(run('순서 b a\n? a → b')[0].verdict,run('? a → b')[0].verdict)
console.log('PASS phrases, warnings, order and cue pairs',data.map(r=>r.pairCount))

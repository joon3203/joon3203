const {model,minimize,witness}=require('./engine'),fs=require('fs'),assert=require('node:assert/strict')
const suite=[[2,2,false],[2,3,false],[2,3,true],[3,2,false]]
let summary=[]
for(const args of suite){
 const m=model(...args),levels=minimize(m)
 const [k,r,weighted]=args
 if(!weighted){
 assert.equal(levels[1].count,(1+3**k)**2)
 assert.equal(levels.at(-1).count,2**(2**(k+1)))
 }
 const data={args,counts:levels.map(p=>p.count),onlyA:minimize(m,[0,1]).map(p=>p.count)}
 if(k===2&&r===2){
 data.delay=[0,0,0]
 for(let i=0;i<m.n;i++)for(let j=0;j<i;j++){
  const path=witness(m,i,j);assert.ok(path)
  assert.equal(path.length,levels.findIndex(p=>p.id[i]!==p.id[j]))
  const end=x=>m.out[path.reduce((s,a)=>m.next[s][a],x)]
  assert.notEqual(end(i),end(j));data.delay[path.length]++
 }
 }
 if(weighted){
 let a=m.pack([1,1,1,1,1,1,1,1]),b=m.pack([2,2,2,2,1,1,1,1])
 assert.equal(witness(m,a,b),null)
 const support=model(2,3,false),c=m.pack([1,2,1,2,2,1,2,1])
 assert.equal(witness(support,a,c),null)
 assert.equal(witness(m,a,c).length,1)
 }
 if(k===3){
 const f=flip=>m.pack(Array.from({length:16},(_,i)=>Number(((i>>3)^(i>>2)^(i>>1)^i^flip)&1)))
 assert.equal(witness(m,f(0),f(1)).length,3)
 }
 summary.push(data)
 if(process.argv.includes('--oracle'))fs.writeFileSync('parts'+summary.length+'.json',JSON.stringify(levels.map(p=>p.id)))
}
fs.writeFileSync('results.json',JSON.stringify(summary,null,2))
console.log(summary)

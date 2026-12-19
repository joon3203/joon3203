const old=require('./baseline').runScript,run=require('./noesis').runScript,A=require('node:assert/strict')
console.log(process.version,process.platform,process.arch)
for(const q of ['최소4','고리','줄']){
 let doc='대응 '+q+'[a b c d e f g h] ≡ '+(q==='줄'?'고리':q)+'[p q r s t u w x]'
 let before=old(doc)[0],after=run(doc)[0]
 for(let k of ['count','differences','visited','verdict'])A.equal(before[k],after[k])
 for(let f of [old,run]){
  let times=[]
  for(let j=0;j<24;j++){let t=performance.now();f(doc);if(j>=3)times.push(performance.now()-t)}
  times.sort((a,b)=>a-b)
  console.log(q,f===old?'091':'092',after.count,after.differences,'min/median/p95 ms',...[0,10,19].map(i=>times[i].toFixed(3)))
 }
}

const fs=require('fs'),assert=require('assert')
let script=fs.readFileSync('NOESIS_Pilot.html','utf8').split('<script>')[1].split('</script>')[0]
let controls={},buttons=[]
const document={getElementById:k=>controls[k]??={querySelectorAll:()=>buttons=Array.from({length:7},()=>({}))},addEventListener:()=>{}}
const requestAnimationFrame=f=>f(),setTimeout=f=>f()
eval(script+`
for(let x=0;x<32;x++){
 const [a,d,c,b,e]=bits(x);assert.equal(truth(x),!!((a&&d)||(c&&d)||(b&&c)||(b&&e)||(a&&e)))
}
for(let k=0;k<1000;k++){
 let q=plan();assert.equal(new Set(q.map(t=>t.x)).size,12)
 for(let s of ['ring','line']){let r=q.filter(t=>t.shape==s);assert.equal(r.length,6);assert.equal(r.filter(t=>truth(t.x)).length,3)}
}
controls.go.onclick()
for(let j=0;j<12;j++){controls[truth(items[j].x)?'y':'n'].onclick();buttons[2].onclick()}
assert.equal(stage,'done');assert(rows.every(t=>t.correct&&t.effort===3));assert(controls.save.href)
console.log('32 patterns, 1000 schedules, full mock session passed')
`)

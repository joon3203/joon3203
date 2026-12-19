const {parse,val,runScript:run}=require('./noesis'),demos=require('./examples'),assert=require('node:assert/strict'),fs=require('fs'),vm=require('vm'),cp=require('child_process')
const names=[...'abcde'],edges=names.flatMap((x,i)=>names.slice(i+1).map(y=>[x,y]))
for(let m=0;m<1024;m++){
 let E=edges.filter((_,i)=>m>>i&1),src=E.map(p=>p.join('&')).join('|')||'0'
 let ast=parse(run('압축 '+src)[0].verdict).ast
 for(let w=0;w<32;w++){
 let x=Object.fromEntries(names.map((v,i)=>[v,w>>i&1]))
 assert.equal(val(ast,x),+E.some(([a,b])=>x[a]&&x[b]))
 }
}
console.log('PASS 1: 1024 graphs x 32 assignments')
assert.deepEqual(run('정의 P = A & B\n정의 Q = P | C\n비교 Q ≡ (A & B) | C')[0].verdict,'동치')
assert.throws(()=>run('정의 P = Q\n정의 Q = P\n판정 Q'),/1행.*순환/)
assert.throws(()=>run('미래 256 A'))
assert.throws(()=>run('판정 A & B & C & D & E & F & G & H & I'))
console.log('PASS 2: nested definitions, cycle, limits')
let d=demos.map(x=>run(x[2]))
assert.equal(d[2][0].reason.length,3)
assert.equal(d[2][1].witnesses.length,2)
assert.equal(d[8][0].reason.length,3)
assert.equal(run('가정 !A\n판정 A')[0].verdict,'반박')
assert.equal(run('가정 !A\n가정 A\n비교 B ≡ B')[0].verdict,'전제 모순')
assert.equal(d[3][1].no,2)
assert.equal(d[1][0].count,6)
assert.equal(d[1][1].differences,1)
assert.equal(run('대응 A → B ≡ Y → X')[0].count,1)
console.log('PASS 3/4/5: cores, witnesses, comparison, permutations')
const states=[0,1,2,3],dnf=mask=>states.filter(x=>mask>>x&1).map(x=>(x&1?'':'!')+'a & '+(x&2?'':'!')+'b').join(' | ')||'0'
let lost=0,late=0,checks=0
for(let m=0;m<256;m++){
 let T=states.map(i=>m>>(2*i)&3),step=[0,1].map(k=>'다음 '+('ab'[k])+' = '+dnf(T.reduce((v,x,i)=>v|((x>>k&1)<<i),0))).join('\n')
 let histories=states.map(i=>{let s='';for(let j=0;j<16;j++){s+=i&1;i=T[i]}return s})
 for(const h of [0,1,2,'끝']){
 let [f,r,z]=run(step+'\n미래 '+h+' a\n보존 '+h+' a / a\n가정 !a\n보존 '+h+' 0 / a')
 let sig=histories.map(s=>s.slice(0,h==='끝'?16:h+1))
 let diff=sig[0]!==sig[2]
 assert.equal(f.groups.length,new Set([sig[0],sig[2]]).size)
 assert.equal(r.verdict,diff?'정보 손실':'충분')
 assert.deepEqual(z.add,diff?['b']:[])
 if(diff)assert.equal(r.first,[...sig[0]].findIndex((x,j)=>x!==sig[2][j]))
 let [all,repair]=run(step+'\n미래 '+h+' a\n보존 '+h+' a / a')
 assert.equal(all.groups.length,new Set(sig).size)
 assert.deepEqual(repair.add,diff||sig[1]!==sig[3]?['b']:[])
 if(h==='끝'&&diff){lost++;if(sig[0][1]===sig[2][1])late++}
 checks++
 }
}
console.log('PASS 6: '+checks+' model / horizon combinations with and without initial constraint. Starting a=0, a eventually differs for '+lost+'/256, delayed beyond first step '+late+'/256.')
const elements={},nav=[],downloads=[],doc={getElementById:k=>elements[k]??={appendChild:b=>nav.push(b)},createElement:()=>({click(){downloads.push(this.download)}})}
let ctx={document:doc,Blob,URL,setTimeout:fn=>fn()}
vm.runInNewContext(fs.readFileSync('NOESIS_R_092.html','utf8').split('<script>')[1].split('</script>')[0],ctx)
assert.equal(nav.length,15)
for(let i=0;i<11;i++){
 nav[i].onclick()
 let data=JSON.parse(cp.execFileSync(process.execPath,['cli.js'],{input:demos[i][2]}))
 assert.deepEqual(data,JSON.parse(vm.runInNewContext('JSON.stringify(result)',ctx)))
 assert.ok(elements.out.innerHTML.includes(data[0].verdict))
 if(i===3)assert.ok(elements.out.innerHTML.includes('<svg'))
}
elements.save.onclick();elements.json.onclick()
assert.deepEqual(downloads,['NOESIS.noe','NOESIS.json'])
elements.src.value='무효';elements.go.onclick();assert.equal(elements.json.disabled,true);elements.reset.onclick()
console.log('PASS 7: CLI and mock DOM equality x 11, SVG, download triggers, invalid input and reset. No browser rendering test.')
assert.deepEqual(d.map(x=>x.map(r=>r.verdict)),[['충분','정보 손실','충분'],['같은 구조','다른 구조','최소2[연기 열 진동]'],['필연','미정'],['고리[a d c b e]','다름'],['정보 손실','충분'],['미정','정보 손실','동치'],['정보 손실','미정'],['2개 묶음','4개 묶음'],['전제 모순'],['미정','정보 손실'],['충분','정보 손실','충분']])
assert.deepEqual(d[0][1].add,['누름'])
console.log('PASS 8: '+d.flat().length+' expected verdicts in 11 examples. 9 and 10: human studies NOT RUN.')

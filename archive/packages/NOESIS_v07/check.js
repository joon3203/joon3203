const assert=require('assert'),fs=require('fs')
eval(fs.readFileSync('engine.js','utf8')+`
let total=0
for(let line of fs.readFileSync('boards.csv','utf8').trim().split(/\\r?\\n/).slice(1)){
 let [w,n,d,t,k,u]=line.split(','),nodes=maskToArray(+w),r=board(4,nodes)
 assert.equal(r.kind,k)
 if(k==='local'){
   assert.equal(r.U.length,u.split(' ').length)
   assert(r.U.length>r.V.length)
 }
 if(k==='tiling'){
   assert.deepEqual(r.pairs.flat().sort((a,b)=>a-b),nodes)
   assert(r.pairs.every(([x,y])=>Math.abs(x%4-y%4)+Math.abs((x>>2)-(y>>2))===1))
 }
 total++
}
assert.equal(total,5746)
let r=board(5,boundary)
assert.equal(r.U.length,4);assert.equal(r.V.length,3)
assert.equal(solve([0,1,2],[[0,1],[1,2],[2,0]]).kind,'unsupported')
console.log('passed',total,r)
`)

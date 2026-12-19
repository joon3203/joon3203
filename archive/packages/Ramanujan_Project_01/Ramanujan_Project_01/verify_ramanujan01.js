const assert=require('node:assert/strict');
const M=require('./ramanujan_math.js');
const tests=['squares','triangular','cubes','fibonacci','geometric','alternating','periodic','trap','prime'];
const rows=[];
for(const task of tests){
 const oracle=M.tasks[task].oracle;
 const observations=Array.from({length:12},(_,i)=>({n:i+1,value:oracle(i+1)}));
 const h=M.hypothesize(observations);
 const check=M.falsify(h.best,oracle,13,25);
 rows.push({task,formula:h.best.formula,fitExact:h.best.exact,checked:check.checked,hit:check.status,n:check.n||''});
 if(['squares','triangular','cubes','fibonacci','geometric','alternating','periodic'].includes(task)){
   assert.equal(h.best.exact,true,`expected exact on observed: ${task}`);
   assert.equal(check.status,'no_counterexample_in_range',`expected to generalize to n<=25: ${task}`);
 }
 if(task==='trap'){
   assert.equal(h.best.formula,'aₙ = n²');
   assert.equal(check.status,'counterexample');
   assert.equal(check.n,13);
   assert.ok(Math.abs(check.predicted-169)<1e-8);
   assert.equal(check.actual,199);
 }
}
assert.equal(M.hypothesize([1,4,9,16,25,36].map((value,i)=>({n:i+1,value}))).best.formula,'aₙ = n²');
console.table(rows);
console.log('All Ramanujan 01 engine tests passed.');

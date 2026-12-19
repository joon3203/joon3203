const assert=require('node:assert/strict');
const M=require('./ramanujan_math.js');
for(const task of ['squares','triangular','cubes','fibonacci','geometric','alternating','periodic','trap','prime']){
 const oracle=M.tasks[task].oracle;
 const observations=Array.from({length:12},(_,i)=>({n:i+1,value:oracle(i+1)}));
 const result=M.hypothesize(observations);
 if(task!=='prime')assert(result.best.exact,task+' should exactly fit initial observations');
 if(task==='trap')assert.equal(M.falsify(result.best,oracle,13,16).n,13);
}
const fib=M.tasks.fibonacci.oracle;
for(let n=8;n<=50;n++){
 const obs=Array.from({length:n},(_,i)=>({n:i+1,value:fib(i+1)}));
 const h=M.hypothesize(obs).best;
 assert.equal(h.kind,'recurrence','Fibonacci model changed at n='+n);
 assert.match(h.formula,/1·aₙ₋1 \+ 1·aₙ₋2/,'Fibonacci coefficients changed at n='+n);
 assert.equal(h.exact,true,'fit failed at n='+n);
 assert.equal(h.predict(n+1),fib(n+1),'next prediction failed at n='+n);
}
const obs=Array.from({length:12},(_,i)=>({n:i+1,value:fib(i+1)}));
const oldHypothesis=M.hypothesize(obs).best;
for(let n=13;n<=45;n++) assert.equal(oldHypothesis.predict(n),fib(n));
console.log('PASS: 9 tasks, Fibonacci 8–50, and frozen Fibonacci hypothesis');

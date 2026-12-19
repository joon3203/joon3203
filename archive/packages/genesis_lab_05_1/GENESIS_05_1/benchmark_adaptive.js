const G=require('./genesis5_core.js'), A=require('./genesis5_adaptive.js');
const num=Number(process.argv[2]||10), n=Number(process.argv[3]||120);
const tasks=['ripple','stripes','stripes_tilt','ripple_steep','rings','bend_wave','checker','double_wave','circle','xor','parabola','highfreq'];
for(const task of tasks){const old=[],next=[],families={};let time=Date.now();for(let i=0;i<num;i++){
  const seed=1010+i*713,ds=G.partition({task,samples:n},seed);
  const oldGp=G.evolveSession({seed:seed+71,train:ds.train,validation:ds.validation,population:100});
  for(let j=0;j<16;j++)oldGp.generation();
  old.push(G.accuracy(G.asSymbol(oldGp.best),ds.test));
  const adaptive=A.fitAdaptive(ds.train,ds.validation,{seed:seed+71,population:100,generations:16});
  next.push(A.trueAcc(ds.test,adaptive.predict));families[adaptive.best.kind]=(families[adaptive.best.kind]||0)+1;
}
const mean=xs=>xs.reduce((s,x)=>s+x,0)/xs.length;
console.log(task.padEnd(14),'old',(100*mean(old)).toFixed(1),'adaptive',(100*mean(next)).toFixed(1),'delta',((mean(next)-mean(old))*100).toFixed(1),'min',(100*Math.min(...next)).toFixed(1),'families',JSON.stringify(families),'seconds',((Date.now()-time)/1000).toFixed(1));
}

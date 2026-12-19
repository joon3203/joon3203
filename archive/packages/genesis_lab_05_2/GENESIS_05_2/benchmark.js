const G=require('./genesis5_core.js'), A=require('./genesis5_adaptive.js');
const tasks=['highfreq','double_wave','checker','ripple','ripple_steep','rings','bend_wave','circle','xor'];
const count=Number(process.argv[2]||3), n=Number(process.argv[3]||120);
for(const task of tasks){let old=[],adapt=[],info=[];let begin=Date.now();for(let i=0;i<count;i++){
 const seed=1010+i*713, ds=G.partition({task,samples:n},seed);
 const prev=A.fitAdaptive(ds.train,ds.validation,{seed:seed+71,population:100,generations:12,enableWide:false});
 const res=A.fitAdaptive(ds.train,ds.validation,{seed:seed+71,population:100,generations:12});
 old.push(A.trueAcc(ds.test,prev.predict));adapt.push(A.trueAcc(ds.test,res.predict));info.push(res.best.kind+':'+res.best.validation.toFixed(2)+(res.best.frequency?'('+res.best.frequency.a.toFixed(1)+','+res.best.frequency.b.toFixed(1)+')':''));
}
const mean=xs=>xs.reduce((a,b)=>a+b,0)/xs.length;
console.log(task.padEnd(14),'old',(100*mean(old)).toFixed(1),'new',(100*mean(adapt)).toFixed(1),'details',info.join(', '),'seconds',((Date.now()-begin)/1000).toFixed(1));
}

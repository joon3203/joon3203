/* GENESIS 05.1 / Adaptive Hypothesis Search.
 * No access to ground truth in fitting. Train/validation/test stay separate.
 * This adds Fourier-style structure induction and a local nonlinear fallback
 * to symbolic GP. All geometric bases below are human-supplied inductive biases.
 */
(function(root,factory){const lib=factory(typeof module!=='undefined'&&module.exports?require('./genesis5_core.js'):root.GENESIS5);if(typeof module!=='undefined'&&module.exports)module.exports=lib;root.GENESIS_ADAPTIVE=lib;})(typeof globalThis!=='undefined'?globalThis:this,function(G){'use strict';
const TINY=1e-12;
const c=v=>({op:'c',v}); const x={op:'x'}, y={op:'y'};
const add=(a,b)=>({op:'add',a,b}), mul=(a,b)=>({op:'mul',a,b}),sq=a=>({op:'sq',a});
function sumParts(parts){if(!parts.length)return c(0);return parts.slice(1).reduce((a,b)=>add(a,b),parts[0]);}
function basis(type,xx,yy){switch(type){case 'linear':return [xx,yy];case 'radial':return [xx*xx+yy*yy,0];case 'product':return [xx*yy,0];case 'bendx':return [xx,yy*yy];case 'bendy':return [yy,xx*xx];case 'hyperbolic':return [xx*xx-yy*yy,0];}return [xx,yy];}
function basisAst(type){switch(type){case 'linear':return [x,y];case 'radial':return [add(sq(x),sq(y)),c(0)];case 'product':return [mul(x,y),c(0)];case 'bendx':return [x,sq(y)];case 'bendy':return [y,sq(x)];case 'hyperbolic':return [{op:'sub',a:sq(x),b:sq(y)},c(0)];}return [x,y];}
function phase(d,x,y){const z=basis(d.type,x,y);return d.a*z[0]+d.b*z[1];}
function spectralCandidates(train,opts={}){
 const maxFrequency=opts.maxFrequency??16, step=opts.gridStep??.5;
 const labelMean=train.reduce((t,d)=>t+(2*d.label-1),0)/Math.max(1,train.length);
 const centered=train.map(d=>2*d.label-1-labelMean);
 const specs=[];
 function one(type,a,b){if(Math.abs(a)+Math.abs(b)<.3)return;
   let s=0,co=0,ss=0,cc=0;for(let i=0;i<train.length;i++){
     const p=phase({type,a,b},train[i].x,train[i].y), u=Math.sin(p),v=Math.cos(p);s+=centered[i]*u;co+=centered[i]*v;ss+=u*u;cc+=v*v;
   }
   const score=(s*s/(ss+TINY)+co*co/(cc+TINY))/(train.length+TINY);
   if(!Number.isFinite(score))return;
   const obj={type,a,b,score};
   // retain strongest local alternatives rather than restricting to one family
   specs.push(obj);
 }
 for(let a=0;a<=maxFrequency+1e-8;a+=step)for(let b=-maxFrequency;b<=maxFrequency+1e-8;b+=step){if(a===0&&b<=0)continue;one('linear',+a.toFixed(4),+b.toFixed(4));}
 for(const typ of ['radial','product','hyperbolic'])for(let k=step;k<=Math.max(maxFrequency,20);k+=step)one(typ,+k.toFixed(4),0);
 for(const typ of ['bendx','bendy'])for(let a=0;a<=maxFrequency;a+=1)for(let b=-maxFrequency;b<=maxFrequency;b+=1)if(a||b)one(typ,a,b);
 specs.sort((a,b)=>b.score-a.score);
 const chosen=[],types={};for(const sp of specs){if(chosen.length>=28)break;if((types[sp.type]||0)>=12)continue;
   if(chosen.some(d=>d.type===sp.type&&Math.abs(d.a-sp.a)<.4&&Math.abs(d.b-sp.b)<.4))continue;
   types[sp.type]=(types[sp.type]||0)+1;chosen.push(sp);
 }
 // Always keep a few candidates of each shape when the global peak is misleading
 for(const type of ['linear','radial','product','bendx','bendy','hyperbolic']){
  let n=chosen.filter(d=>d.type===type).length;
  for(const sp of specs){if(n>=3)break;if(sp.type!==type||chosen.includes(sp))continue;chosen.push(sp);n++;}
 }
 return chosen;
}
function fitLogistic(data,d,opts={}){
 const n=data.length;let w=[0,0,0,0,0];if(!n)return w;
 const v=data.map(row=>{const p=phase(d,row.x,row.y);return [1,Math.sin(p),Math.cos(p),row.x,row.y,row.label]});
 const steps=opts.steps??380, rate=opts.learningRate??1.3,lambda=opts.lambda??.009;
 for(let iteration=0;iteration<steps;iteration++){
   const g=[0,0,0,0,0];for(const z of v){let raw=0;for(let j=0;j<5;j++)raw+=w[j]*z[j];raw=Math.max(-25,Math.min(25,raw));const p=1/(1+Math.exp(-raw)),delta=p-z[5];for(let j=0;j<5;j++)g[j]+=delta*z[j];}
   for(let j=0;j<5;j++){const regular=j===0?0:lambda*w[j];w[j]-=(rate/Math.sqrt(1+iteration*.004))*(g[j]/n+regular);}
 }
 return w;
}
function spectralPredictOne(d,w,x0,y0){const p=phase(d,x0,y0);return +(w[0]+w[1]*Math.sin(p)+w[2]*Math.cos(p)+w[3]*x0+w[4]*y0>0);}
function trainAcc(data, fn){let hits=0;for(const row of data)hits+=(fn(row.x,row.y)===row.label);return hits/Math.max(1,data.length);}
function trueAcc(data, fn){let hits=0;for(const row of data)hits+=(fn(row.x,row.y)===row.truth);return hits/Math.max(1,data.length);}
function logisticLoss(data,d,w){let loss=0;for(const row of data){const p=phase(d,row.x,row.y);const z=w[0]+w[1]*Math.sin(p)+w[2]*Math.cos(p)+w[3]*row.x+w[4]*row.y;loss+=Math.log1p(Math.exp(-Math.abs(z)))+Math.max(z,0)-row.label*z;}return loss/Math.max(1,data.length);}
function spectralTree(d,w){const base=basisAst(d.type),p=[];
 if(Math.abs(d.a)>1e-9)p.push(mul(c(d.a),base[0]));if(Math.abs(d.b)>1e-9)p.push(mul(c(d.b),base[1]));
 const theta=sumParts(p),out=[];
 if(Math.abs(w[0])>1e-6)out.push(c(w[0]));
 if(Math.abs(w[1])>1e-6)out.push(mul(c(w[1]),{op:'sin',a:theta}));
 if(Math.abs(w[2])>1e-6)out.push(mul(c(w[2]),{op:'cos',a:theta}));
 if(Math.abs(w[3])>1e-6)out.push(mul(c(w[3]),x));
 if(Math.abs(w[4])>1e-6)out.push(mul(c(w[4]),y));
 return sumParts(out);
}
function refine(train,orig){ // optimize frequency locally using *training loss only*, not test/validation
 let d={...orig},w=fitLogistic(train,d,{steps:200}),best=logisticLoss(train,d,w);
 for(const delta of [.45,.22,.11]){
   for(let i=0;i<3;i++){
    let moved=false;for(const [da,db] of [[delta,0],[-delta,0],[0,delta],[0,-delta]]){
      if(d.type==='radial'||d.type==='product'||d.type==='hyperbolic'){if(db)continue;}
      const trial={...d,a:d.a+da,b:d.b+db};if(Math.abs(trial.a)>72||Math.abs(trial.b)>72)continue;
      const tw=fitLogistic(train,trial,{steps:150});const loss=logisticLoss(train,trial,tw);
      if(loss<best-0.00001){d=trial;w=tw;best=loss;moved=true;}
    }if(!moved)break;
   }
 }
 return {d,w:fitLogistic(train,d)};
}
function periodicLearner(train,validation,opts={}){
 const specs=spectralCandidates(train,opts);
 const preliminary=specs.map(d=>{const w=fitLogistic(train,d,{steps:250});return {d,w,loss:logisticLoss(train,d,w)};}).sort((a,b)=>a.loss-b.loss);
 const finalists=preliminary.slice(0,Math.max(2,opts.refineTop??5));
 const fitted=finalists.map(t=>refine(train,t.d));
 const all=fitted.concat(preliminary.slice(5,10));
 let best=null;for(const {d,w} of all){const pred=(x,y)=>spectralPredictOne(d,w,x,y);
   const acc=trainAcc(validation,pred),tr=trainAcc(train,pred),simplicity=0.0004*(Math.abs(d.a)+Math.abs(d.b));
   const objective=0.84*acc+0.16*tr-simplicity;
   if(!best||objective>best.objective){const tree=spectralTree(d,w);best={name:'주기·기하 구조 탐색',kind:'periodic',pred,predict:pred,tree,fit:{threshold:0,right:true},expression:G.expr(tree),frequency:d,weights:w,training:tr,validation:acc,objective};}
 }
 return best;
}
// Gaussian RBF kernel ridge classifier via small linear system (n<=400).
function ridgeSolve(A,y){const n=y.length;const x=new Float64Array(n),L=new Float64Array(n*n);
 for(let i=0;i<n;i++)for(let j=0;j<=i;j++){let v=A[i*n+j];for(let k=0;k<j;k++)v-=L[i*n+k]*L[j*n+k];if(i===j)L[i*n+j]=Math.sqrt(Math.max(1e-8,v));else L[i*n+j]=v/L[j*n+j];}
 const z=new Float64Array(n);for(let i=0;i<n;i++){let v=y[i];for(let k=0;k<i;k++)v-=L[i*n+k]*z[k];z[i]=v/L[i*n+i];}
 for(let i=n-1;i>=0;i--){let v=z[i];for(let k=i+1;k<n;k++)v-=L[k*n+i]*x[k];x[i]=v/L[i*n+i];}
 return x;
}
function kernelLearner(train,validation,opts={}){const n=train.length;if(!n)return null;
 const distances=[];for(let i=0;i<n;i++)for(let j=i+1;j<n;j++)distances.push((train[i].x-train[j].x)**2+(train[i].y-train[j].y)**2);
 distances.sort((a,b)=>a-b);const median=distances[Math.floor(distances.length/2)]||1;
 const candidates=[];
 for(const scale of [.055,.18,.55,1.5]){const bw2=Math.max(.004,median*scale),A=new Float64Array(n*n);for(let i=0;i<n;i++)for(let j=0;j<=i;j++){const r2=(train[i].x-train[j].x)**2+(train[i].y-train[j].y)**2;const v=Math.exp(-r2/bw2)+(i===j?.08:0);A[i*n+j]=A[j*n+i]=v;}
  const target=new Float64Array(train.map(d=>2*d.label-1)),alpha=ridgeSolve(A,target);
  const pred=(x,y)=>{let score=0;for(let i=0;i<n;i++){const d=train[i],dist=(d.x-x)**2+(d.y-y)**2;score+=alpha[i]*Math.exp(-dist/bw2);}return +(score>0)};
  const acc=trainAcc(validation,pred);candidates.push({name:'국소 커널 기억',kind:'kernel',predict:pred,expression:`RBF kernel · bandwidth²=${bw2.toFixed(3)}`,training:trainAcc(train,pred),validation:acc,objective:.84*acc+.16*trainAcc(train,pred)-.006,nSupport:n,bw2});
 }return candidates.sort((a,b)=>b.objective-a.objective)[0];}

// GENESIS 05.2 — adaptive wide-band spectral search.
// No access to ground-truth rules or test labels. Candidate scoring uses
// training labels, and the final model is selected using held-out validation.
// Scans generic plane-wave hypotheses beyond the original ±16 frequency limit.
function wideBandCandidates(train,opts={}){
 const maxF=opts.wideMaxFrequency??58, step=opts.wideStep??.5;
 const upper=Math.round(maxF/step), n=train.length, keep=opts.wideKeep??32;
 const centered=train.map(row=>2*row.label-1);
 const shortlist=[];
 // Remove the class-average component. Helps reject spurious modes in unbalanced data.
 const avg=centered.reduce((a,b)=>a+b,0)/Math.max(1,n);
 const labels=centered.map(z=>z-avg);
 for(let ai=0;ai<=upper;ai++){
   const a=+(ai*step).toFixed(5);
   for(let bi=-upper;bi<=upper;bi++){
     if(ai===0&&bi<=0)continue;
     const b=+(bi*step).toFixed(5);
     if(Math.hypot(a,b)<16.5)continue;  // Existing low-band scan handles these.
     let sy=0,cy=0,ss=0,cc=0;
     for(let i=0;i<n;i++){
       const p=a*train[i].x+b*train[i].y;
       const sn=Math.sin(p),cs=Math.cos(p);
       sy+=labels[i]*sn;cy+=labels[i]*cs;
       ss+=sn*sn;cc+=cs*cs;
     }
     const score=(sy*sy/(ss+TINY)+cy*cy/(cc+TINY))/Math.max(1,n);
     if(shortlist.length===keep&&score<=shortlist[shortlist.length-1].score)continue;
     const entry={type:'linear',a,b,score};
     let ix=0;while(ix<shortlist.length&&shortlist[ix].score>score)ix++;
     shortlist.splice(ix,0,entry);if(shortlist.length>keep)shortlist.pop();
   }
 }
 // Diversity: keep separated frequency peaks so the refinement does not
 // waste all restarts on one local maximum.
 const diverse=[];
 for(const d of shortlist){
   if(diverse.some(q=>Math.hypot(q.a-d.a,q.b-d.b)<1.0))continue;
   diverse.push(d);if(diverse.length>=10)break;
 }
 return diverse;
}
function wideBandLearner(train,validation,opts={}){
 const hypotheses=wideBandCandidates(train,opts);
 let best=null;
 for(const initial of hypotheses){
   const fit=refine(train,initial);  // local coefficient tuning
   const d=fit.d,w=fit.w;
   const pred=(x,y)=>spectralPredictOne(d,w,x,y);
   const acc=trainAcc(validation,pred),tr=trainAcc(train,pred);
   // Penalty controls high-frequency hypothesis explosion when data are sparse.
   const complexityPenalty=.0012*(Math.abs(d.a)+Math.abs(d.b))/20;
   const objective=.84*acc+.16*tr-complexityPenalty-.003;
   if(!best||objective>best.objective){
     const tree=spectralTree(d,w);
     best={name:'광대역 주기 구조 탐색',kind:'wide_spectral',predict:pred,pred,tree,fit:{threshold:0,right:true},expression:G.expr(tree),frequency:d,weights:w,training:tr,validation:acc,objective};
   }
 }
 return best;
}

function logisticLearner(train,validation){const linear=G.fitLinear(train);const pred=(x,y)=>linear.predict(x,y);const val=trainAcc(validation,pred);return {kind:'linear',name:'선형 규칙',predict:pred,expression:`선형 경계`,training:trainAcc(train,pred),validation:val,objective:.84*val+.16*trainAcc(train,pred)};}
function gpLearner(train,validation,opts={}){const run=G.evolveSession({seed:opts.seed??123,train,validation,population:opts.population??110,macro:opts.macro??[],seedExpressions:opts.seedExpressions??[]});for(let i=0;i<(opts.generations??20);i++)run.generation();const b=run.best,sp=G.asSymbol(b);const pred=(x,y)=>G.predict(sp,x,y);const val=trainAcc(validation,pred);return {kind:'gp',name:'진화적 기호 수식',predict:pred,expression:G.expr(b.tree),tree:G.clone(b.tree),fit:b.fit,training:trainAcc(train,pred),validation:val,objective:.84*val+.16*trainAcc(train,pred)-.003,history:run.history};}
function fitAdaptive(train,validation,opts={}){
 const periodic=periodicLearner(train,validation,opts),kernel=kernelLearner(train,validation,opts),linear=logisticLearner(train,validation);
 const gp=opts.skipGP?null:gpLearner(train,validation,opts);
 const candidates=[periodic,kernel,linear,gp].filter(Boolean);
 candidates.sort((a,b)=>b.objective-a.objective);
 // Only broaden the search when the initial hypothesis families fail validation.
 // This trigger uses observed training/validation data, NEVER the hidden rule.
 const initial=candidates[0];
 if(opts.enableWide!==false && initial.validation < (opts.wideTrigger??.84)){
   const wide=wideBandLearner(train,validation,opts);
   if(wide)candidates.push(wide);
 }
 candidates.sort((a,b)=>b.objective-a.objective);
 const best=candidates[0];
 const reliable=best.validation>=.75;
 return {best,candidates,reliable,explanation:`${best.name} 선택 · 내부 검증 ${(100*best.validation).toFixed(1)}% · ${reliable?'잠정적 적합':'규칙 미확인'}`,predict:(x,y)=>best.predict(x,y)};
}
return {fitAdaptive,periodicLearner,kernelLearner,logisticLearner,gpLearner,spectralCandidates,wideBandLearner,wideBandCandidates,trainAcc,trueAcc,evalPhase:phase,G};
});

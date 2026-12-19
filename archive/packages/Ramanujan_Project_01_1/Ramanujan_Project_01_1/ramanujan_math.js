/* RAMANUJAN 01 — sequence hypothesis synthesis & falsification.
   The learner receives ONLY the observed (n, a_n) pairs; the oracle is used by
   the browser AFTER a hypothesis is frozen, solely for out-of-sample tests.
   Methods: sparse symbolic basis construction, polynomial extrapolation,
   periodic templates, and linear recurrence induction.
   All operators/families are human-defined: this is NOT automatic proof.
*/
(function(root,factory){const v=factory();if(typeof module!=='undefined'&&module.exports)module.exports=v;root.RAMANUJAN_MATH=v;})(typeof globalThis!=='undefined'?globalThis:this,function(){'use strict';
 const tasks={
  squares:{name:'제곱수',description:'자연수의 제곱',oracle:n=>n*n},
  triangular:{name:'삼각수',description:'1부터 n까지의 합',oracle:n=>n*(n+1)/2},
  cubes:{name:'세제곱',description:'세제곱 수열',oracle:n=>n*n*n},
  fibonacci:{name:'피보나치',description:'앞 두 항의 합',oracle:n=>{let a=1,b=1;for(let i=3;i<=n;i++){const v=a+b;a=b;b=v;}return n===1?1:b;}},
  geometric:{name:'기하급수',description:'2의 거듭제곱',oracle:n=>Math.pow(2,n)},
  alternating:{name:'홀짝 결합',description:'다항식 + 교대 부호',oracle:n=>n*n+(n%2?-1:1)},
  periodic:{name:'3주기 순환',description:'숨겨진 주기 3의 수열',oracle:n=>[2,-1,4][(n-1)%3]},
  trap:{name:'반례 함정',description:'12항 이후 규칙이 바뀌는 수열',oracle:n=>n<=12?n*n:n*n+30},
  prime:{name:'소수 수열',description:'단순 규칙으로 설명하기 어려운 경우',oracle:n=>{let k=0,t=1;while(k<n){t++;let p=true;for(let j=2;j*j<=t;j++)if(t%j===0){p=false;break;}if(p)k++;}return t;}},
  custom:{name:'직접 입력',description:'외부 정답 없이 가설만 생성',oracle:null}
 };
 const basis=[
  {id:'one',label:'1',f:n=>1,cost:1},
  {id:'n',label:'n',f:n=>n,cost:1},
  {id:'n2',label:'n²',f:n=>n*n,cost:2},
  {id:'n3',label:'n³',f:n=>n*n*n,cost:3},
  {id:'n4',label:'n⁴',f:n=>Math.pow(n,4),cost:5},
  {id:'alt',label:'(-1)ⁿ',f:n=>n%2?-1:1,cost:3},
  {id:'pow2',label:'2ⁿ',f:n=>Math.pow(2,n),cost:4},
  {id:'pow3',label:'3ⁿ',f:n=>Math.pow(3,n),cost:5}
 ];
 function combinations(arr,max=3){const out=[];function run(start,current){if(current.length){out.push([...current]);}if(current.length>=max)return;for(let i=start;i<arr.length;i++){current.push(arr[i]);run(i+1,current);current.pop();}}run(0,[]);return out;}
 function solve(A,b){const n=b.length,M=A.map((r,i)=>r.concat([b[i]]));for(let c=0;c<n;c++){let mx=c;for(let r=c+1;r<n;r++)if(Math.abs(M[r][c])>Math.abs(M[mx][c]))mx=r;if(Math.abs(M[mx][c])<1e-9)return null;[M[c],M[mx]]=[M[mx],M[c]];const p=M[c][c];for(let j=c;j<=n;j++)M[c][j]/=p;for(let r=0;r<n;r++){if(r===c)continue;const fac=M[r][c];for(let j=c;j<=n;j++)M[r][j]-=fac*M[c][j];}}return M.map(r=>r[n]);}
 // Fit on normalized features for numerical stability (n up to 18 in default UI).
 function regression(points,fs){const p=fs.length;const scale=fs.map(f=>Math.max(1,...points.map(pt=>Math.abs(f(pt.n))))), X=points.map(pt=>fs.map((f,i)=>f(pt.n)/scale[i]));const A=Array.from({length:p},()=>Array(p).fill(0)),b=Array(p).fill(0);
  for(let k=0;k<points.length;k++)for(let i=0;i<p;i++){b[i]+=X[k][i]*points[k].value;for(let j=0;j<p;j++)A[i][j]+=X[k][i]*X[k][j];}
  const coef=solve(A,b);return coef?.map((a,i)=>a/scale[i])||null;
 }
 function nice(x){if(!Number.isFinite(x))return 'NaN';if(Math.abs(x)<1e-9)return '0';for(const d of [1,2,3,4,5,6,8,10,12,16,24]){const n=Math.round(x*d);if(Math.abs(x-n/d)<1e-7)return d===1?''+n:`${n}/${d}`;}return String(+x.toFixed(4));}
 function expression(terms,coef){const parts=[];for(let i=0;i<coef.length;i++){if(Math.abs(coef[i])<1e-8)continue;const c=nice(coef[i]),v=terms[i].label;parts.push(v==='1'?c:((c==='1'?'':c==='-1'?'-':c+'·')+v));}return parts.length?parts.join(' + ').replace(/\+ -/g,'− '):'0';}
 function quality(points,pred){const errors=points.map(p=>pred(p.n)-p.value);const scale=Math.max(1,...points.map(p=>Math.abs(p.value)));const rmse=Math.sqrt(errors.reduce((s,e)=>s+e*e,0)/errors.length);return {rmse,relative:rmse/scale,exact:errors.every(e=>Math.abs(e)<1e-5)};}
 function hypothesize(observed){if(!Array.isArray(observed)||observed.length<5)throw Error('최소 5개 관측이 필요합니다.');
  const points=[...observed].sort((a,b)=>a.n-b.n).map(p=>({n:Number(p.n),value:Number(p.value)}));
  if(points.some(p=>!Number.isInteger(p.n)||p.n<1||!Number.isFinite(p.value)))throw Error('자연수 인덱스와 유한한 수열값만 입력할 수 있습니다.');
  if(new Set(points.map(p=>p.n)).size!==points.length)throw Error('중복 인덱스가 있습니다.');
  const candidates=[];
  function offer(kind,formula,predict,complexity,detail){const q=quality(points,predict);if(!Number.isFinite(q.relative))return;candidates.push({kind,formula,predict,complexity,...q,score:q.relative+complexity*.002,detail});}
  // Symbolic library search: basis terms combined by sparse linear combinations.
  for(const ids of combinations(basis,3)){
   if(ids.length>points.length-2)continue;
   const coeffs=regression(points,ids.map(t=>t.f));if(!coeffs)continue;
   const pred=n=>ids.reduce((sum,t,i)=>sum+coeffs[i]*t.f(n),0);
   const active=ids.filter((t,i)=>Math.abs(coeffs[i])>1e-7);
   if(!active.length)continue;
   const cost=active.reduce((s,t)=>s+t.cost,0)+active.length;
   offer('symbolic',`aₙ = ${expression(ids,coeffs)}`,pred,cost,`기초 연산을 조합한 ${active.length}항 기호식`);
  }
  // Periodic structural proposal: only if each residue has >=2 observations.
  for(let period=2;period<=Math.min(7,Math.floor(points.length/2));period++){
   const buckets=Array.from({length:period},()=>[]);
   for(const p of points)buckets[(p.n-1)%period].push(p.value);
   if(buckets.some(b=>b.length<2))continue;
   const vals=buckets.map(b=>b.reduce((a,c)=>a+c,0)/b.length);
   offer('periodic',`aₙ = P[(n−1) mod ${period}], P=[${vals.map(nice).join(', ')}]`,n=>vals[(n-1)%period],4+period,`주기 ${period}의 순환 가설`);
  }
  // Recurrence: a(n) = b + c1*a(n-1) [+ c2*a(n-2)].
  // Prediction uses only initially observed seeds, never future oracle values.
  const isConsecutive=points.every((p,i)=>p.n===i+1);
  if(isConsecutive){for(const order of [1,2]){
   if(points.length<order+5)continue;
   // Long exponential sequences make unscaled normal equations ill-conditioned.
   // Fit on a bounded early window, then validate against ALL observed terms.
   // Never let later large Fibonacci values destabilize coefficients already
   // supported by the initial data.
   const rows=points.slice(order,Math.min(points.length,12)).map(p=>({n:p.n,value:p.value}));
   const raw=regression(rows,[()=>1,...Array.from({length:order},(_,j)=>n=>points[n-2-j].value)]);
   if(!raw)continue;
   function snap(v){for(const d of [1,2,3,4,5,6,8,10,12,16,24]){const k=Math.round(v*d)/d;if(Math.abs(v-k)<1e-6*Math.max(1,Math.abs(v)))return k;}return v;}
   const rounded=raw.map(snap);
   const seeds=points.slice(0,order).map(p=>p.value);
   const makePred=coef=>n=>{if(!Number.isInteger(n)||n<1)return NaN;if(n<=order)return seeds[n-1];const v=[...seeds];for(let j=order+1;j<=n;j++){let a=coef[0];for(let k=1;k<=order;k++)a+=coef[k]*v[j-1-k];if(!Number.isFinite(a)||Math.abs(a)>1e70)return NaN;v.push(a);}return v[n-1];};
   const rawPred=makePred(raw),roundPred=makePred(rounded);
   const rawQ=quality(points,rawPred),roundQ=quality(points,roundPred);
   const roundedFits=points.every(pt=>Math.abs(roundPred(pt.n)-pt.value)<=1e-8*Math.max(1,Math.abs(pt.value)));
   // A simple rational coefficient is preferable only if ALL observed terms
   // support it; otherwise preserve the numerical fit.
   const coef=roundedFits?rounded:raw;
   const pred=roundedFits?roundPred:rawPred;
   const rhs=coef.slice(1).map((c,i)=>`${nice(c)}·aₙ₋${i+1}`);
   if(Math.abs(coef[0])>1e-7)rhs.push(nice(coef[0]));
   offer('recurrence',`aₙ = ${rhs.join(' + ').replace(/\+ -/g,'− ')}  (n>${order})`,pred,4+order*2,`${order}차 선형 점화식`);
  }}
  // exact first, then simplicity, with numerical error kept nonzero.
  candidates.sort((a,b)=>Number(b.exact)-Number(a.exact)||(a.exact?(a.complexity-b.complexity):(a.score-b.score))||a.rmse-b.rmse);
  return {best:candidates[0],runners:candidates.slice(1,7),candidateCount:candidates.length,observed:points};
 }
 function falsify(hypothesis,oracle,start,end){if(typeof oracle!=='function')return {status:'unavailable',checked:0};
  for(let n=start;n<=end;n++){const actual=oracle(n),predicted=hypothesis.predict(n);if(!Number.isFinite(predicted)||Math.abs(actual-predicted)>1e-4*Math.max(1,Math.abs(actual)))return {status:'counterexample',n,actual,predicted,checked:n-start+1};}
  return {status:'no_counterexample_in_range',checked:Math.max(0,end-start+1),start,end};
 }
 function preview(hypothesis,start,count=6){return Array.from({length:count},(_,i)=>{const n=start+i;return {n,pred:hypothesis.predict(n)};});}
 return {tasks,hypothesize,falsify,preview,nice,regression};
});

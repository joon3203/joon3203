/* Ramanujan 02: exact rational single-variable polynomial certificate checker.
   NO numeric sampling can produce status PROVED. No arbitrary eval. */
(function(root,factory){const lib=factory();if(typeof module!=='undefined'&&module.exports)module.exports=lib;root.RAMANUJAN02=lib;})(typeof globalThis!=='undefined'?globalThis:this,()=>{
  function gcd(a,b){a=a<0n?-a:a;b=b<0n?-b:b;while(b){[a,b]=[b,a%b];}return a||1n;}
  function r(a,b=1n){a=BigInt(a);b=BigInt(b);if(b===0n)throw Error('0으로 나눌 수 없습니다');if(b<0n){a=-a;b=-b;}const g=gcd(a,b);return {n:a/g,d:b/g};}
  const zz=()=>r(0), one=()=>r(1);
  function ra(a,b){return r(a.n*b.d+b.n*a.d,a.d*b.d)}
  function rn(a){return r(-a.n,a.d)}
  function rm(a,b){return r(a.n*b.n,a.d*b.d)}
  function rd(a,b){if(!b.n)throw Error('0으로 나눌 수 없습니다');return r(a.n*b.d,a.d*b.n)}
  function str(a){return a.d===1n?String(a.n):`${a.n}/${a.d}`}
  const constant=q=>new Map(q.n?[[0,q]]:[]), variable=()=>new Map([[1,one()]]);
  function coeffs(p){return Array.from(p.entries()).sort((a,b)=>a[0]-b[0]).map(([d,c])=>[d,str(c)])}
  function pa(a,b){const p=new Map(a);for(const [d,c] of b){const v=ra(p.get(d)||zz(),c);if(v.n)p.set(d,v);else p.delete(d);}return p}
  function pn(p){return new Map([...p].map(([d,c])=>[d,rn(c)]))}
  function ps(a,b){return pa(a,pn(b))}
  function pm(a,b){const p=new Map();for(const [i,x] of a)for(const [j,y] of b){if(i+j>30)throw Error('다항식 차수 한도(30)를 넘었습니다');const v=ra(p.get(i+j)||zz(),rm(x,y));if(v.n)p.set(i+j,v);else p.delete(i+j);}return p}
  function pd(a,b){if(b.size!==1||!b.has(0))throw Error('상수가 아닌 식으로 나누기는 아직 지원하지 않습니다');return new Map([...a].map(([d,c])=>[d,rd(c,b.get(0))]));}
  function pw(a,k){if(!Number.isInteger(k)||k<0||k>30)throw Error('지수는 0~30 정수여야 합니다');let p=constant(one()),q=a;while(k){if(k%2)p=pm(p,q);k=Math.floor(k/2);if(k)q=pm(q,q);}return p}
  function value(p,n){n=BigInt(n);let v=zz();for(const [i,c] of p)v=ra(v,rm(c,r(n**BigInt(i))));return v}
  function parse(src){if(src.length>500)throw Error('수식은 500자 이하로 입력하세요');const s=src.replace(/\s+/g,'').replace(/\*\*/g,'^');const tokens=s.match(/\d+|n|[()+*\/\-^]/g)||[];if(tokens.join('')!==s)throw Error('허용되지 않는 문자 또는 연산입니다');let i=0;
    function prim(){if(tokens[i]==='('){i++;const e=expr();if(tokens[i++]!==')')throw Error('괄호를 확인하세요');return e;}if(/^\d+$/.test(tokens[i]||'')){return constant(r(tokens[i++]));}if(tokens[i]==='n'){i++;return variable();}throw Error(`올바르지 않은 수식: ${tokens[i]||'끝'}`)}
    function unary(){if(tokens[i]==='+'){i++;return unary()}if(tokens[i]==='-'){i++;return pn(unary())}return power()}
    function power(){let a=prim();if(tokens[i]==='^'){i++;const k=tokens[i++];if(!/^\d+$/.test(k||''))throw Error('지수는 0 이상의 정수만 가능합니다');a=pw(a,Number(k));}return a}
    function term(){let a=unary();while(tokens[i]==='*'||tokens[i]==='/'){let op=tokens[i++],b=unary();a=op==='*'?pm(a,b):pd(a,b);}return a}
    function expr(){let a=term();while(tokens[i]==='+'||tokens[i]==='-'){let op=tokens[i++],b=term();a=op==='+'?pa(a,b):ps(a,b);}return a}
    const out=expr();if(i!==tokens.length)throw Error(`이해할 수 없는 구문: ${tokens[i]}`);return out;
  }
  function proof(lhs,rhs){const l=parse(lhs),rr=parse(rhs),d=ps(l,rr);if(!d.size)return {status:'PROVED',text:'양변의 차이 다항식이 계수별로 정확히 0이므로 모든 n에서 성립합니다.',details:'차이의 0 아닌 계수: 없음'};for(let n=0;n<=35;n++)if(value(d,n).n)return {status:'DISPROVED',text:`반례 n=${n}에서 좌변 ${str(value(l,n))}, 우변 ${str(value(rr,n))}`,details:'차이 다항식의 계수: '+JSON.stringify(coeffs(d))};throw Error('반례 탐색 한도 오류')}
  function sumproof(degree,F){degree=Number(degree);if(!Number.isInteger(degree)||degree<0||degree>8)throw Error('합의 지수는 0~8 사이여야 합니다');const p=parse(F),minus1=pa(variable(),constant(r(-1)));let shift=constant(zz());for(const [i,c]of p)shift=pa(shift,pm(pw(minus1,i),constant(c)));const residual=ps(ps(p,shift),pw(variable(),degree));const base=value(p,0);if(!base.n&&!residual.size)return {status:'PROVED',text:`F(0)=0이고 F(n)-F(n-1)=n^${degree}가 모든 n에서 성립합니다. 수학적 귀납법으로 증명됩니다.`,details:'기초 조건: 0, 귀납 차이의 0 아닌 계수: 없음'};let witness=0;for(let n=1;n<=35;n++)if(value(residual,n).n){witness=n;break;}return {status:'DISPROVED',text:`귀납 조건 불충족. F(0)=${str(base)}, 귀납 단계의 불일치 예시 n=${witness}.`,details:'귀납 차이의 계수: '+JSON.stringify(coeffs(residual))}}
  function hypothesisSequence(text, actualNext=null){
    const fields=text.split(',').map(v=>v.trim());
    if(fields.length<4||fields.length>30||fields.some(v=>!/^[-+]?\d+$/.test(v)))throw Error('쉼표로 구분한 정수 4~30개를 입력하세요');
    const v=fields.map(v=>BigInt(v));let rows=[v];
    while(rows[rows.length-1].length>1){const prev=rows[rows.length-1];rows.push(prev.slice(1).map((a,i)=>a-prev[i]));}
    let degree=-1;
    for(let d=0;d<=Math.min(6,v.length-2);d++){const r0=rows[d];if(r0.every(x=>x===r0[0])){degree=d;break;}}
    if(degree<0)return {status:'INCONCLUSIVE',text:'현재 탐색 범위(6차 이하 다항식)에 들어맞는 규칙을 찾지 못했습니다.',details:'이는 규칙이 존재하지 않는다는 뜻이 아닙니다. 점화식·주기·다른 구조의 탐색이 필요합니다.'};
    function binom(n,k){let out=1n;for(let j=1n;j<=k;j++)out=out*(n-j+1n)/j;return out;}
    const prediction=rows.slice(0,degree+1).reduce((a,row,i)=>a+binom(BigInt(v.length),BigInt(i))*row[0],0n);
    const formula=rows.slice(0,degree+1).map((row,i)=>`${row[0]}·C(n-1,${i})`).join(' + ');
    if(actualNext===null)return {status:'CONJECTURE',text:`${degree}차 다항식으로 ${v.length}개의 관측을 설명합니다. 다음 항(n=${v.length+1})의 예측: ${prediction}`,details:`뉴턴 차분 가설: ${formula}\n무한한 n에 대한 증명은 아닙니다.`};
    const actual=BigInt(actualNext);
    if(prediction!==actual)return {status:'DISPROVED',text:`반례 n=${v.length+1}. 예측 ${prediction}, 실제 관측 ${actual}.`,details:`${degree}차 다항식 가설은 현재 관측과 일치했지만 새로운 항에서 실패했습니다.`};
    return {status:'CONJECTURE',text:`새로운 항(n=${v.length+1})도 ${prediction}으로 맞혔습니다.`,details:'추가 관측까지 맞힌 것과 모든 자연수에서 증명된 것은 다릅니다.'};
  }
  const defaultTrap='1,4,9,16,25,36,49,64,81,100,121,144';
  function sampleTrap(){return hypothesisSequence(defaultTrap,199)}
  function sampleConjecture(){return hypothesisSequence(defaultTrap)}
  function finiteProduct(){return {status:'TEMPLATE',text:'Re(s)>0이면 |p^(-s)|<1이므로 1-p^(-s)≠0입니다. 따라서 유한한 오일러 곱은 0이 아닙니다.',details:'이것은 알려진 수학적 논증의 템플릿입니다. 실제 ζ(s)의 무영점 정리를 증명한 결과가 아닙니다.'};}
  function limitGap(){return {status:'DISPROVED',text:'∏(k=1..N) k/(k+1)=1/(N+1)>0 이지만, N→∞일 때 극한은 0입니다.',details:'“모든 유한곱이 0이 아님 → 무한극한도 0이 아님”은 일반적으로 거짓입니다.'};}
  return {parse,proof,sumproof,hypothesisSequence,sampleTrap,sampleConjecture,finiteProduct,limitGap};
});

// 현재 자바스크립트 엔진의 문서당 시간. 사용: node engine_time.js <noesis.js>
const {runScript}=require(require('path').resolve(process.argv[2]));const v=[...'abcdefgh'];
const D={
 '판정 8변수':'가정 a → b\n가정 b → c\n가정 c → d\n가정 d → e\n가정 e → f\n가정 f → g\n가정 g → h\n가정 a\n판정 h',
 '압축 8변수 고리':'압축 고리['+v.join(' ')+']',
 '대응 8변수 대칭식':'대응 최소4['+v.join(' ')+'] ≡ 최소4[p q r s t u w x]',
 '대응 8변수 고리':'대응 고리['+v.join(' ')+'] ≡ 고리[p q r s t u w x]',
 '보존 끝 8변수':v.map((x,i)=>`다음 ${x} = ${v[(i+1)%8]} ^ ${x}`).join('\n')+'\n보존 끝 a;b / a',
 '미래 끝 8변수 계수기':v.map((x,i)=>`다음 ${x} = ${x} ^ (${i?v.slice(0,i).join(' & '):'1'})`).join('\n')+'\n미래 끝 h'};
console.log('문서,ms');for(const [k,d] of Object.entries(D)){runScript(d);let b=1e9;for(let i=0;i<5;i++){const t=process.hrtime.bigint();runScript(d);b=Math.min(b,Number(process.hrtime.bigint()-t)/1e6)}console.log(k+','+b.toFixed(2))}

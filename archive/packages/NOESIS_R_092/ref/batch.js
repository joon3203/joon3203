// 여러 문서를 한 프로세스에서 실행. 표준입력: JSON 문자열 배열, 표준출력: 결과 배열. 사용: node batch.js <noesis.js 경로>
const {runScript}=require(require('path').resolve(process.argv[2]));
const docs=JSON.parse(require('fs').readFileSync(0,'utf8'));
process.stdout.write(JSON.stringify(docs.map(d=>{try{return {ok:runScript(d)}}catch(e){return {err:e.message}}})));

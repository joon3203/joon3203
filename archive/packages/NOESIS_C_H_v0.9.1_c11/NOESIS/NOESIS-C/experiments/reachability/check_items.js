// 여러 참가자의 전체 문항을 내보낸다. verify_items.py가 다른 코드로 정답을 다시 계산한다.
const c=require('./core.js'),out=[];for(let i=0;i<+process.argv[2];i++)for(const cond of ['문장','그림']){const p=c.plan('점검'+i,cond);[...p.sessions,...p.sessions.map(c.shorten)].forEach(s=>s.blocks.forEach(b=>b.items.forEach(x=>out.push({p:i+cond,s:s.day,b:b.id,kind:b.kind,...x,cue:c.cues(x.E,x.P)}))))}
process.stdout.write(JSON.stringify(out));

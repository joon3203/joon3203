/* 다 자란 그림: 그 뜻에서 따라 나오는 줄기 가운데 더 줄일 수 없는 것을 모두 그린 것 (블레이크 1937의 표준형, 소함의 전부).
 * 같은 뜻이면 반드시 같은 그림이 된다. */
const Grow=(()=>{
function all(L){const r=[];const n=3**L.length;for(let c=0;c<n;c++){let x=c;const u=[],d=[];for(const l of L){const t=x%3;x=(x-t)/3;if(t===1)u.push(l);if(t===2)d.push(l)}r.push({u,d})}return r.sort((a,b)=>a.u.length+a.d.length-b.u.length-b.d.length)}
const sub=(a,b)=>a.u.every(x=>b.u.includes(x))&&a.d.every(x=>b.d.includes(x));
const val=(L,w)=>Object.fromEntries(L.map((x,i)=>[x,w>>i&1]));
const ok=(k,v)=>k.u.some(x=>!v[x])||k.d.some(x=>v[x]);
function worlds(K,L){const r=[];for(let w=0;w<1<<L.length;w++){const v=val(L,w);if(K.every(k=>ok(k,v)))r.push(v)}return r}
function fromWorlds(W,L,A=all(L)){const out=[];for(const k of A)if(!out.some(o=>sub(o,k))&&W.every(v=>ok(k,v)))out.push(k);return out}
const grow=(K,L,A)=>fromWorlds(worlds(K,L),L,A);
const key=K=>K.map(k=>[...k.u].sort().join('')+'>'+[...k.d].sort().join('')).sort().join(' ');
return {all,worlds,fromWorlds,grow,key,val,ok}})();
if(typeof module!=='undefined')module.exports=Grow;

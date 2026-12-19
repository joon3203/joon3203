/* 빛결의 계산. 그림 하나 = 줄기의 모음. 줄기 {u:[위],d:[아래]}: 위가 모두 밝으면 아래 하나는 밝다.
 * 위가 비면 샘(늘 빛이 옴), 아래가 비면 막힘(그럴 수 없음). 등의 상태: 1 밝음, 0 어둠, 없음 모름 */
const Bit=(()=>{
/* 규칙 하나: 마지막 남은 자리가 떠맡는다. 반환: 바뀐 순서, 부딪힌 줄기 */
function flow(K,s0){const s={...s0},order=[];for(let go=1;go;){go=0;for(let i=0;i<K.length;i++){const {u,d}=K[i];if(u.some(x=>s[x]===0)||d.some(x=>s[x]===1))continue;const U=u.filter(x=>s[x]!==1),D=d.filter(x=>s[x]!==0);if(U.length+D.length===0)return {s,order,clash:i};if(U.length+D.length===1){const x=U[0]||D[0],v=U.length?0:1;s[x]=v;order.push({x,v,by:i});go=1}}}return {s,order,clash:null}}
/* 해 보기: 모르는 등을 한쪽으로 켜 보고 부딪히면 반대가 맞다 */
function tryout(K,s0){let r=flow(K,s0),s=r.s,tried=[];if(r.clash!==null)return {...r,tried};const L=[...new Set(K.flatMap(k=>[...k.u,...k.d]))];for(let go=1;go;){go=0;for(const x of L)if(s[x]===undefined)for(const v of[0,1]){const t=flow(K,{...s,[x]:v});if(t.clash!==null){tried.push({x,v});const n=flow(K,{...s,[x]:1-v});s=n.s;if(n.clash!==null)return {s,clash:n.clash,tried};go=1;break}}}return {s,clash:null,tried}}
/* 확인용 정답: 모든 경우를 세어 정해지는 등을 찾는다 */
function truth(K,s0,L){const n=L.length,sum=L.map(()=>0);let c=0;for(let w=0;w<1<<n;w++){const v=Object.fromEntries(L.map((x,i)=>[x,w>>i&1]));if(L.some(x=>s0[x]!==undefined&&s0[x]!==v[x]))continue;if(K.every(({u,d})=>u.some(x=>!v[x])||d.some(x=>v[x]))){c++;L.forEach((x,i)=>sum[i]+=v[x])}}if(!c)return null;const s={};L.forEach((x,i)=>{if(sum[i]===0)s[x]=0;if(sum[i]===c)s[x]=1});return s}
return {flow,tryout,truth}})();
if(typeof module!=='undefined')module.exports=Bit;

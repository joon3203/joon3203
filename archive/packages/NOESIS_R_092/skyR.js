// Hard possibility and statistical mass are intentionally independent.
const Sky={
 assess({wet,water},r=.3,w=.2){
  for(const p of [r,w])if(!Number.isFinite(p)||p<0||p>1)throw RangeError('확률 범위')
  for(const b of [wet,water])if(![0,1,undefined].includes(b))throw TypeError('관찰은 0, 1 또는 미확인')
  let a=0,b=0,seen=new Set()
  for(const x of [0,1])for(const y of [0,1]){
   if(wet!==undefined&&wet!==(x|y)||water!==undefined&&water!==y)continue
   seen.add(x)
   const mass=(x?r:1-r)*(y?w:1-w)
   b+=mass;a+=x*mass
  }
  return {logic:!seen.size?'모순':seen.size===2?'미정':seen.has(1)?'필연':'반박',p:b?a/b:null}
 },
 cloud(ups,c){
  if(!ups.length||!ups.every(u=>[0,1,undefined].includes(u))||![0,1,undefined].includes(c))throw TypeError('전제와 예외 입력 확인')
  if(ups.includes(0))return 'inactive'
  if(c===1)return 'blocked'
  if(ups.includes(undefined))return 'unknown'
  return c===0?'lamp':'pending'
 },
 steps:['4의 배수','4 × 어떤 수','2 × (2 × 어떤 수)','짝수'],
 words:{wear:['옷','신발','모자'],쓰다:['모자','글','도구']},
 scenes:['옷','신발','모자','글','도구'],
 covers(s){return Object.keys(this.words).filter(w=>this.words[w].includes(s))}
}
if(typeof module!=='undefined')module.exports=Sky

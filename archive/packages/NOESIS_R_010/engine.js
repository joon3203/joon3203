'use strict'
// A, B are observable clues. Q is the question. Cell order 000,001,...,111.
const ids=n=>Array.from({length:n},(_,i)=>i)
function model(k,radix,weighted=false){
 const width=2**(k+1), n=radix**width
 if(n>65536)throw Error('state limit')
 const moves=ids(k*2).map(a=>'ABCD'[a>>1]+'='+(a&1))
 const pow=ids(width).map(i=>radix**i)
 const cells=id=>pow.map(p=>Math.floor(id/p)%radix)
 const pack=row=>row.reduce((s,x,i)=>s+x*pow[i],0)
 const rows=ids(n).map(cells)
 const out=rows.map(row=>{
  let one=0,total=0
  row.forEach((x,i)=>{total+=x;one+=(i&1)*x})
  if(!total)return '모순'
  if(!weighted)return !one?'거짓':one===total?'참':'미정'
  let a=one,b=total;while(b)[a,b]=[b,a%b]
  return one/a+'/'+total/a
 })
 const next=rows.map(row=>moves.map((_,a)=>row.reduce((s,x,i)=>s+(((i>>(k-(a>>1)))&1)===(a&1)?pow[i]*x:0),0)))
 return {n,moves,out,next,rows,pack}
}
function classes(arr){
 const map=new Map(),id=arr.map(v=>{if(!map.has(v))map.set(v,map.size);return map.get(v)})
 return {id,count:map.size}
}
function minimize(m,allowed=m.moves.map((_,i)=>i)){
 let part=classes(m.out),levels=[part]
 for(;;){
  const next=classes(m.next.map((row,i)=>[part.id[i],...allowed.map(a=>part.id[row[a]])].join(',')))
  if(next.count===part.count)return levels
  part=next;levels.push(part)
 }
}
function witness(m,x,y,allowed=m.moves.map((_,i)=>i)){
 const pending=[[x,y,[]]],seen=new Set()
 for(const [i,j,path] of pending){
  if(m.out[i]!==m.out[j])return path
  const key=i*m.n+j
  if(seen.has(key))continue
  seen.add(key)
  for(const a of allowed)pending.push([m.next[i][a],m.next[j][a],path.concat(a)])
 }
 return null
}
if(typeof module!=='undefined')module.exports={model,minimize,witness}

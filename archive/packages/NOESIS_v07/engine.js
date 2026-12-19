// Input: vertices and legal pairs. No preassigned board colors.
function solve(nodes, links) {
 const graph=new Map(nodes.map(x=>[x,[]]))
 for(const [a,b] of links){graph.get(a).push(b);graph.get(b).push(a)}
 const sign=new Map()
 for(const root of nodes){
  if(sign.has(root))continue
  sign.set(root,1)
  const queue=[root]
  for(const i of queue)for(const j of graph.get(i)){
    if(!sign.has(j)){sign.set(j,-sign.get(i));queue.push(j)}
    if(sign.get(i)===sign.get(j))return {kind:'unsupported'}
  }
 }
 const P=nodes.filter(i=>sign.get(i)===1),M=nodes.filter(i=>sign.get(i)===-1)
 if(P.length!==M.length)return {kind:'imbalance',P,M}
 function search(pool,k,start,list){
   if(list.length===k){
     const V=[...new Set(list.flatMap(i=>graph.get(i)))]
     if(V.length<k)return {kind:'local',P,M,U:list,V}
     return
   }
   for(let i=start;i<=pool.length-k+list.length;i++){
     const v=search(pool,k,i+1,[...list,pool[i]])
     if(v)return v
   }
 }
 for(let k=1;k<=P.length;k++){
  let v=search(P,k,0,[])||search(M,k,0,[])
  if(v)return v
 }
 const taken=new Set(),pairs=[]
 function place(k){
  if(k===P.length)return true
  for(const j of graph.get(P[k]))if(!taken.has(j)){
   taken.add(j);pairs.push([P[k],j])
   if(place(k+1))return true
   taken.delete(j);pairs.pop()
  }
  return false
 }
 if(!place(0))throw Error('검증 실패')
 return {kind:'tiling',P,M,pairs}
}
function board(n,nodes){
 const links=[]
 for(let v of nodes)for(let j of nodes)if(v<j&&Math.abs(v%n-j%n)+Math.abs(Math.floor(v/n)-Math.floor(j/n))===1)links.push([v,j])
 return solve(nodes,links)
}
const maskToArray=w=>Array.from({length:16},(_,i)=>i).filter(i=>(w>>i)&1)
const boundary=[2,3,5,6,7,9,12,13,14,16,17,20,21,22,23,24]

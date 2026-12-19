// Build a matched pair from two explicit graphs using the same labelled vertices.
const {graph}=require('./noesis')
function matched(a,b,labels,s,t,directed,cue,id){
 if(!labels.includes(s)||!labels.includes(t)||new Set(labels).size!==labels.length)throw Error('이름표 확인')
 const pairs=[a,b].map(edges=>{
   if(!edges.every(e=>e.length===2&&e.every(x=>labels.includes(x))))throw Error('길 확인')
   let item=graph(edges,s,t,directed).item
   item.관계=edges.map(e=>e.map(x=>labels.indexOf(x)))
   item.출발=labels.indexOf(s);item.목표=labels.indexOf(t)
   item.짝=id;item.단서=cue(item.관계,item.출발,item.목표)
   return item
 })
 if(pairs[0].정답===pairs[1].정답||pairs[0].단서!==pairs[1].단서)throw Error('단서가 다르거나 답이 같아.')
 return pairs
}
module.exports={matched}
if(require.main===module){
 const cue=(e,s,t)=>[e.length,e.filter(([a])=>a===s).length,e.filter(([,b])=>b===t).length,+e.some(([a,b])=>a===s&&b===t)].join(',')
 console.log(JSON.stringify(matched([[0,2],[2,1],[3,4],[4,5]],[[0,2],[2,5],[3,4],[4,1]],[0,1,2,3,4,5],0,1,true,cue,'p01'),null,2))
}

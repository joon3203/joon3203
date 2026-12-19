assert.equal(state.code,'고리[a d c b e]')
for(let b of $('presets').children){
 b.onclick();assert(state);console.log(state.code)
 $('compare').onclick();assert(witness);$('counter').onclick()
 let prev=state.code;$('reuse').onclick();assert.equal(state.code,prev)
 $('reset').onclick();assert(Object.values(values).every(x=>!x))
}
assert.equal(compare(examples[0][1],examples[0][2]).count,2)
for(let src of ['(','고리[a b]','a b','x;alert(0)','a#b','!','줄[a,b,]','1 1','a&&','[b]','a & b & c & d & e & f & g & h & i'])assert.throws(()=>compile(src))
for(let [x,y] of [['a->b','!a|b'],['a->b->c','!a|!b|c'],['!(a||b)','!a & !b'],['(a&b)|(!a&b)','b'],['a|!a','1'],['a&!a','0'],['최소2[(a | b) c d]','((a|b)&c)|((a|b)&d)|(c&d)'],['정확1[!a !b]','a^b'],['__proto__ | constructor','constructor | __proto__']])assert.equal(compare(x,y).count,0)
let names='abcde',edges=[]
for(let i=0;i<5;i++)for(let j=i+1;j<5;j++)edges.push([i,j])
let freq={},essential={},csv=['mask,used,kind,code,base,min,order']
for(let m=0;m<1024;m++){
 let pairs=edges.filter((e,i)=>m>>i&1),expr=pairs.map(([i,j])=>'('+names[i]+'&'+names[j]+')').join('|')||'0'
 let c=compile(expr),out=parse(c.code)
 freq[c.kind]=(freq[c.kind]||0)+1
 if(c.use.length===5)essential[c.kind]=(essential[c.kind]||0)+1
 csv.push([m,c.use.length,c.kind,JSON.stringify(c.code),c.layout?.base,c.layout?.min,c.layout?.order.map(i=>c.use[i]).join('')].join(','))
 for(let w=0;w<32;w++)assert.equal(val(out.ast,env([...names],w)),+pairs.some(([i,j])=>(w>>i&1)&&(w>>j&1)))
}
fs.writeFileSync('graphs.csv',csv.join('\n'))
console.log(freq,essential)
let count=0
for(let n=3;n<=8;n++){
 const letters=[...'abcdefgh'].slice(0,n)
 for(let mask=0;mask<1<<n;mask++)for(let ring of [false,true]){
  let keys=letters.map((x,i)=>(mask>>i&1?'!':'')+x)
  let src=keys.slice(0,n-1+Number(ring)).map((x,i)=>x+'&'+keys[(i+1)%n]).reverse().join('|')
  const z=compile(src)
  assert(z.kind===(ring?'고리':'줄')||(ring&&n===3&&z.kind==='최소2'))
  for(let w=0;w<1<<n;w++){
    let r=w^mask,expected=+(!!(r&(r>>1))||!!(ring&&(r&1)&&(r>>(n-1)&1)))
    assert.equal(z.raw[w],expected)
  }
  count++
 }
}
console.log(count,'signed expressions')
for(let [a,b] of [['고리[a b c d]','줄[a b c d]'],['a | (b & c)','(a|b) & c'],['망[a b, b c, a d, a c]','a&b|b&c|a&d|a&c']]){
 let r=compare(a,b);if(r.count){let e=env(r.names,r.first);assert.notEqual(val(parse(a).ast,e),val(parse(b).ast,e))}
}
for(let v of ['a|!a','a & (b | c)','a & b | b & c | a & c | a & d','1','0','고리[a b c d e f g h]','(a&b)|(!a&c)']){
 $('source').value=v;run();assert(state)
 for(let i=0;i<state.raw.length;i++){values=env(state.names,i);paint();assert.equal($('truth').textContent.endsWith('1'),!!state.raw[i])}
}
console.log('interaction logic passed')

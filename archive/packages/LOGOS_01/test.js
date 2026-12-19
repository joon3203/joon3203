const L=require('./core'),cases=require('./cases'),assert=require('node:assert/strict')
const expected=[[7,0,2,7],[7,0,2,7],[28,20,0,16],[5,2,4,5],[1,0,2,1],[3,3,1,1],[2,0,0,6],[1,0,0,1],[0,0,0,1]]
cases.forEach(({doc},i)=>assert.deepEqual(L.run(doc).counts,expected[i]))
const copy=i=>structuredClone(cases[i].doc)
let tested=0
for(let n=1;n<=4;n++)for(let m=1;m<=4;m++){
 const rows=Array.from({length:n},(_,i)=>'r'+i),cols=Array.from({length:m},(_,i)=>'c'+i)
 const a=copy(0),b=copy(1)
 a.sorts={학생:rows,책:cols};b.worlds=[b.root,...rows];b.links.가능=rows.map(x=>[b.root,x]);b.sorts.방법=cols
 a.facts=rows.flatMap(x=>cols.map(y=>[a.root,'읽음',[x,y],'?']))
 b.facts=rows.flatMap(x=>cols.map(y=>[x,'작동',[y],'?']))
 let A=L.build(a),B=L.build(b),gap=0
 for(let k=0;k<2**(n*m);k++){
  let union=0,intersection=(1<<m)-1,filled=0
  for(let i=0;i<n;i++){let row=(k>>(i*m))&((1<<m)-1);intersection&=row;filled+=+(row>0)}
  let result=[+(filled===n),+(intersection!==0)]
  assert.deepEqual(A.eval(k),result);assert.deepEqual(B.eval(k),result)
  gap+=result[0]-result[1];tested++
 }
 assert.equal(gap,(2**m-1)**n-2**(n*m)+(2**n-1)**m)
}
for(let r=0;r<16;r++){
 let d=copy(5);d.worlds.pop();d.facts.pop()
 d.links.가능=d.worlds.flatMap(x=>d.worlds.map(y=>[x,y])).filter((_,i)=>r>>i&1)
 assert.equal(L.run(d).counts[2]===0,!!(r&1))
 d.A=copy(6).A;d.B=copy(6).B
 assert.equal(L.run(d).counts[1]+L.run(d).counts[2],0)
}
let d=copy(5);d.links.가능=[];d.facts=[];d.B=['dia','가능',['atom','P']]
assert.deepEqual(L.run(d).counts,[0,0,1,0])
d.B[2][1]='Q';assert.throws(()=>L.run(d))
d=copy(5);d.assume=[d.B,['not',d.B]];assert.equal(L.run(d).total,0)
d=copy(0);d.A=d.A[3];assert.throws(()=>L.run(d))
d=copy(0);d.A[3][3][2]='y';assert.throws(()=>L.run(d))
console.log('PASS 9 examples, '+tested+' matrices x 2, 16 frames x 4 valuations, empty links, inconsistent assumptions, validation')

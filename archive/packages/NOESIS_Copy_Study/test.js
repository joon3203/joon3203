const fs=require('fs'),assert=require('assert'),E={}
const document={getElementById:k=>E[k]??={setAttribute(){}}}
eval(fs.readFileSync('NOESIS_Copy.html','utf8').split('<script>')[1].split('</script>')[0]+`
assert.equal($('answer').textContent,'DDDD')
const cases=fs.readFileSync('cases.csv','utf8').trim().split('\\n').filter(x=>x.startsWith('4,1,'))
for(const line of cases){
 const [n,g,d,s,out]=line.split(',')
 $(d==1?'right':'left').onclick()
 $('order').value=orders.findIndex((_,i)=>source(+d,i).join('')===s)
 $('order').onchange()
 for(let j=0;j<3;j++)$('next').onclick()
 assert.equal($('answer').textContent,[...out].map(x=>'ABCD'[x]).join(''))
 assert.equal(step,3);$('prev').onclick();assert.equal(step,2)
 $('reset').onclick();assert.equal(step,0)
}
console.log(cases.length+' pass')
`)

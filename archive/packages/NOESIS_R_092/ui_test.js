const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict')
const els={},get=q=>els[q]??={focus(){},appendChild(){},querySelector:get}
const context={document:{querySelector:get,getElementById:get,createElement:()=>({})}}
function load(f){vm.runInNewContext(fs.readFileSync(f,'utf8').split('<script>')[1].split('</script>')[0],context)}
load('NOESIS_Sky_R.html')
const click=(n,k)=>get('#b'+n).onclick({target:{closest:()=>({dataset:{k}})}})
for(let i=0;i<5;i++)click(2,i)
assert.match(get('#a2').innerHTML,/100%/)
for(let i=2;i>=0;i--)click(3,i)
assert.ok(get('#a3').innerHTML.includes('>?</text>'))
for(let i=0;i<3;i++)click(4,i)
load('NOESIS_R_092.html')
vm.runInNewContext('for(let i=0;i<15;i++){choose(i);if(!result)throw Error(el("out").textContent)}',context)
console.log('PASS 15 R examples, 5 probability, 3 exception, 3 proof selections, simulated DOM')

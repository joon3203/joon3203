const fs=require('fs'),assert=require('assert'),e={}
const document={getElementById:id=>e[id]??={value:'1',setAttribute(){}}}
eval(fs.readFileSync('NOESIS_Light.html','utf8').split('<script>')[1].split('</script>')[0]+`
for (let count of [9,8]){
 $(count===9?'nine':'eight').onclick()
 for(let j=0;j<=7;j++){
  $('slider').value=j;$('slider').oninput()
  assert.equal(parseInt($('result').textContent),count===9?Math.min(j+2,3):Math.min(j+2,8))
 }
}
console.log('16 states pass')
`)

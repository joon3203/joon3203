const fs=require('fs'),assert=require('assert'),D={}
function element(){return {children:[],style:{},append(x){this.children.push(x)},setAttribute(){},replaceChildren(){this.children=[]}}}
const document={getElementById:id=>D[id]??=element(),createElement:element}
eval(fs.readFileSync('NOESIS_07.html','utf8').split('<script>')[1].split('</script>')[0]+`
for(let i=0;i<5;i++){
 $('cases').children[i].onclick()
 for(let j=0;j<3;j++){$('steps').children[j].onclick();assert.equal($('grid').children.length,n*n)}
 console.log($('title').textContent)
 for(let j=0;j<n*n;j++){$('grid').children[j].onclick();$('grid').children[j].onclick()}
 $('reset').onclick()
}
`)

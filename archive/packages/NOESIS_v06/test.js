const fs=require('fs'),assert=require('assert')
let html=fs.readFileSync('NOESIS_06.html','utf8'),code=html.split('<script>')[1].split('</script>')[0]
let elements={}
function el(){return {value:'',style:{},children:[],setAttribute(){},replaceChildren(){this.children=[]},append(x){this.children.push(x)},querySelectorAll(){return []}}}
const document={getElementById:id=>elements[id]??=el(),createElement:el}
eval(code+'\n'+fs.readFileSync('checks.js','utf8'))

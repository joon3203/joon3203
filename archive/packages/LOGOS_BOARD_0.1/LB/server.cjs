const ai=require('./ai.cjs')
const http=require('http'),fs=require('fs'),os=require('os'),QR=require('./QRCode'),crypto=require('crypto')
process.chdir(__dirname)
const ips=Object.values(os.networkInterfaces()).flat().filter(x=>x.family==='IPv4'&&!x.internal&&/^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(x.address)).map(x=>x.address)
const key='/'+crypto.randomBytes(16).toString('hex')+'/',file='session.jsonl'
const log=fs.existsSync(file)?fs.readFileSync(file,'utf8').split('\n').filter(Boolean).map(JSON.parse):[],ids=new Set(log.map(o=>o.id))
http.createServer((req,res)=>{
 const send=(s,type='application/json',status=200)=>{res.writeHead(status,{'Content-Type':type,'Cache-Control':'no-store','Referrer-Policy':'no-referrer','X-Frame-Options':'DENY'});res.end(s)}
 if(!req.url.startsWith(key))return send('',undefined,404)
 const path=req.url.slice(key.length)
 if(!path)return send(fs.readFileSync('LB.html'),'text/html; charset=utf-8')
 if(path==='pair'){
 if(req.socket.remoteAddress!=='127.0.0.1')return send('[]')
 return send(JSON.stringify(ips.map(ip=>{
 const url='http://'+ip+':8765'+key,q=new QR(4,1);q.addData(url);q.make()
 let d='';for(let i=0;i<33;i++)for(let j=0;j<33;j++)if(q.isDark(i,j))d+='M'+j+' '+i+'h1v1h-1z'
 return {url,d}
 })))}
 if(/^pull\?\d+$/.test(path))return send(JSON.stringify({ops:log.slice(+path.slice(5)),ai:ai.state}))
 if(!['push','toggle','ask'].includes(path)||req.method!=='POST'||req.headers.origin!=='http://'+req.headers.host)return send('',undefined,403)
 let buf='';req.on('data',x=>{buf+=x;if(buf.length>4000000)req.destroy()})
 req.on('end',()=>{try{
 const o=JSON.parse(buf)
 if(path!=='push'){if(req.socket.remoteAddress!=='127.0.0.1')return send('',undefined,403);ai[path](o);return send('true')}
 if(typeof o.id!=='string'||!(typeof o.target==='string'||(Array.isArray(o.p)&&o.p.every(a=>Array.isArray(a)&&a.length===4&&a.every(Number.isFinite))&&typeof o.c==='string'&&Number.isFinite(o.w))))throw Error()
 if(!ids.has(o.id)){fs.appendFileSync(file,JSON.stringify(o)+'\n');log.push(o);ids.add(o.id)}
 send('true')
 }catch{send('false',undefined,400)}})
}).listen(8765,'0.0.0.0',()=>{
 const url='http://127.0.0.1:8765'+key
 console.log('LOGOS BOARD   '+url+'\n종료 Ctrl+C')
 if(process.platform==='darwin')require('child_process').spawn('open',[url])
})

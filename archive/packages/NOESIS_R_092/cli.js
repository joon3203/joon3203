const fs=require('fs'),{runScript}=require('./noesis')
try {console.log(JSON.stringify(runScript(fs.readFileSync(process.argv[2]||0,'utf8')),null,2))}
catch(e){console.error(e.message);process.exitCode=1}

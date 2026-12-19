class Input extends AudioWorkletProcessor {
 constructor(){super();this.samples=new Float32Array(2048);this.pos=0}
 process(inputs){
  const x=inputs[0][0];if(!x)return true;
  for(const sample of x){
   this.samples[this.pos++]=sample;
   if(this.pos===this.samples.length){
    this.port.postMessage(this.samples);this.pos=0
   }
  }
  return true
 }
}
registerProcessor('jupiter-input',Input);

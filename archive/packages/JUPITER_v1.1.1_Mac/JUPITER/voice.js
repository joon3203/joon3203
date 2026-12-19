// Capture stays in this tab. No command execution or AI requests here.
const voiceUI=(()=>{
 const mic=$('#mic'),wake=$('#wake'),msg=$('#voiceMsg'),meter=$('#meter'),q=$('#q');
 let status='',session=null;
 const labels={ready:'한국어 · Mac에서 인식',warming:'음성 모델 준비 중…',off:'음성 꺼짐 · Start.command로 설치',error:'음성 준비 실패'};
 $('#retry').onclick=async()=>{try{await api('retry');refresh()}catch(e){msg.textContent=e.message}};
 function sync(next,detail,engine){
  if(engine){
   labels.ready='한국어 · '+(engine==='cpu'?'CPU · Whisper Base':'MLX · Whisper Turbo');
   $('#retry').hidden=next!=='error';
   $('#diag').textContent=(detail||'')+(next==='error'&&engine==='mlx'?'\n계속 실패하면 서버를 끄고 bash Rescue.command 로 실행해줘.':'')
  }
  if(status!==next&&!session)msg.textContent=labels[next]||'음성 연결 확인 중';
  status=next;mic.disabled=!!session&&session.waiting||status!=='ready';wake.disabled=!!session||status!=='ready';
 }
 function release(s){
  clearTimeout(s.timeout);
  if(s.node){s.node.disconnect();if(s.node.port)s.node.port.onmessage=null;else s.node.onaudioprocess=null}
  if(s.stream)s.stream.getTracks().forEach(t=>t.stop());
  if(s.ctx&&s.ctx.state!=='closed')s.ctx.close().catch(()=>{});
  s.node=s.stream=s.ctx=null;meter.value=0
 }
 function end(note){
  let s=session;session=null;
  if(s){release(s);s.abort.abort()}
  mic.textContent='말하기';$('#cancelVoice').hidden=true;mic.classList.remove('live');sync(status);msg.textContent=note;
 }
 function pcm(chunks,rate){
  const size=chunks.reduce((n,c)=>n+c.length,0),all=new Float32Array(size);
  let at=0;for(const c of chunks){all.set(c,at);at+=c.length}
  const ratio=rate/16000,out=new Int16Array(Math.min(480000,Math.floor(size/ratio)));
  for(let i=0;i<out.length;i++){
   const a=Math.floor(i*ratio),b=Math.max(a+1,Math.floor((i+1)*ratio));let sum=0;
   for(let k=a;k<b;k++)sum+=all[k];
   out[i]=Math.round(Math.max(-1,Math.min(1,sum/(b-a)))*32767)
  }
  return out
 }
 async function finish(s){
  if(session!==s||s.waiting)return;
  if(!s.ctx||s.voiced<.12){end('말소리가 짧아. 다시 말해줘.');return}
  s.waiting=true;mic.disabled=true;msg.textContent='Mac에서 음성 분석 중…';
  let audio=pcm(s.chunks,s.ctx.sampleRate);s.chunks=[];
  if(!s.wake)release(s);
  try{
   const r=await fetch('/speech',{method:'POST',headers:{'Content-Type':'application/octet-stream','X-Jupiter':key},body:audio,signal:s.abort.signal});
   if(!r.ok)throw Error('연결이 끊겼어. 작업실을 다시 열어줘.');
   const d=await r.json();if(session!==s)return;if(d.error)throw Error(d.error);
   if(s.wake&&!d.wake){
    s.waiting=false;s.voiced=s.quiet=s.duration=0;mic.disabled=false;msg.textContent='“주피터”로 시작하는 문장을 기다리는 중';return
   }
   if(!d.text&&d.wake&&s.wake){
    end('듣고 있어. 명령을 말해줘.');start(false);return
   }
   if(!d.text){end('잘 듣지 못했어. 다시 시도해줘.');return}
   const text=mode==='local'&&!q.value.trim()?d.command:d.text;
   q.setRangeText(text,q.selectionStart,q.selectionEnd,'end');
   end('인식 원문 · '+d.raw+'  /  확인 후 ⌘ + Enter');q.focus({preventScroll:true})
  }catch(e){if(session===s)end(e.message)}
 }
 function frame(s,x){
  if(session!==s||s.waiting||!s.ctx)return;
  let power=0;for(let y of x)power+=y*y;
  const rms=Math.sqrt(power/x.length),dt=x.length/s.ctx.sampleRate;
  meter.value=Math.min(1,7*Math.sqrt(rms)*.65);
  s.chunks.push(x);s.duration+=dt;
  if(rms>.009){s.voiced+=dt;s.quiet=0}else s.quiet+=dt;
  if(s.voiced<.12&&s.quiet>.42){s.voiced=0;s.chunks.shift();s.duration-=dt}
  if(s.duration>=28||(s.voiced>=.12&&s.quiet>=1.15))finish(s)
 }
 async function start(listen){
  if(session||busy||status!=='ready'||document.hidden)return;
  if(!navigator.mediaDevices||!window.AudioContext){msg.textContent='최신 Chrome이나 Safari에서 열어줘.';return}
  if(window.speechSynthesis)speechSynthesis.cancel();
  const s=session={wake:listen,waiting:false,abort:new AbortController(),chunks:[],duration:0,quiet:0,voiced:0};
  $('#cancelVoice').hidden=false;wake.disabled=true;mic.disabled=true;msg.textContent='마이크 권한 확인 중…';
  try{
   const ctx=s.ctx=new AudioContext();
   await ctx.resume();if(session!==s)return;
   const stream=await navigator.mediaDevices.getUserMedia({audio:{channelCount:1,noiseSuppression:true,echoCancellation:true,autoGainControl:true}});
   if(session!==s){stream.getTracks().forEach(t=>t.stop());return}
   s.stream=stream;
   stream.getAudioTracks()[0].onended=()=>{if(session===s)end('마이크 연결이 끊겼어.')};
   const src=ctx.createMediaStreamSource(stream);
   if(ctx.audioWorklet){
    await ctx.audioWorklet.addModule('/pcm.js');if(session!==s)return;
    s.node=new AudioWorkletNode(ctx,'jupiter-input');s.node.port.onmessage=e=>frame(s,e.data)
   }else{
    s.node=ctx.createScriptProcessor(2048,1,1);s.node.onaudioprocess=e=>frame(s,e.inputBuffer.getChannelData(0).slice())
   }
   const mute=ctx.createGain();mute.gain.value=0;src.connect(s.node);s.node.connect(mute);mute.connect(ctx.destination);
   s.timeout=setTimeout(()=>{if(session===s)end('대기 시간이 끝나 마이크를 껐어.')},listen?180000:45000);
   mic.disabled=false;mic.classList.add('live');mic.textContent=listen?'대기 종료':'인식 완료';
   msg.textContent=listen?'최대 3분 · “주피터, 계산기 열어 줘”처럼 말해줘.':'듣고 있어 · 잠시 멈추면 입력돼.'
  }catch(e){if(session===s)end(e.name==='NotAllowedError'?'브라우저와 macOS 설정에서 마이크 권한을 허용해줘.':'마이크 시작 실패 · '+e.name)}
 }
 mic.onclick=()=>session?(session.wake?end('대기 종료'):finish(session)):start(false);
 wake.onclick=()=>start(true);$('#cancelVoice').onclick=()=>end('음성 입력 취소');
 document.addEventListener('keydown',e=>{
  if(e.repeat||e.isComposing)return;
  if(e.key==='Escape'&&session)end('음성 입력 취소');
  if(e.code==='Space'&&e.ctrlKey&&e.shiftKey){e.preventDefault();mic.click()}
 });
 document.addEventListener('visibilitychange',()=>{if(document.hidden&&session)end('탭 이동으로 마이크를 껐어.')});
 window.addEventListener('pagehide',()=>{if(session)end('입력 종료')});
 return {sync,stop:()=>{if(session)end('음성 입력 취소')},active:()=>!!session}
})();

'use strict';

const $ = id => document.getElementById(id);
const TITLE = {agent:'AUTONOMOUS AGENT',chat:'AI CHAT',lab:'RSI LAB',history:'EXPERIMENTS',about:'ABOUT'};
const STORAGE = 'recursivelm-v06-messages';
const MODEL_STORAGE = 'recursivelm-v06-chat-model';
let messages = [];
let currentJob = null;
let lastHandled = null;
let lastLogFingerprint = '';
let toastTimer = null;
let pilotHydrated = false;
let lastAgentRefreshId = null;

function toast(message){
  const el=$('toast'); el.textContent=message; el.classList.add('show');
  clearTimeout(toastTimer); toastTimer=setTimeout(()=>el.classList.remove('show'),4200);
}
async function api(url,options={}){
  const resp=await fetch(url,{cache:'no-store',...options});
  let data={}; try {data=await resp.json();} catch (_) {throw Error('서버 응답을 읽을 수 없어.');}
  if(!resp.ok)throw Error(data.error||'요청 처리 실패');
  return data;
}
const post=(url,body)=>api(url,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)});

function navigate(page){
  document.querySelectorAll('.page').forEach(el=>el.classList.toggle('active',el.id==='page-'+page));
  document.querySelectorAll('.nav-btn').forEach(el=>el.classList.toggle('active',el.dataset.page===page));
  $('breadcrumbTitle').textContent=TITLE[page];
  if(page==='history')loadHistory();
  if(page==='agent')loadAgentArtifacts();
}
function persist(){
  try {localStorage.setItem(STORAGE,JSON.stringify(messages.slice(-30)));} catch (_) {}
}
function addBubble(role,text,pending=false){
  const el=document.createElement('div'); el.className='chat-line '+role;
  const icon=document.createElement('span'); icon.className='role-icon'; icon.textContent=role==='user'?'U':'R';
  const bubble=document.createElement('div'); bubble.className='bubble'+(pending?' pending':'');bubble.textContent=text;
  el.append(icon,bubble);$('chatMessages').append(el);
  $('chatMessages').scrollTop=$('chatMessages').scrollHeight;
  return bubble;
}
function renderChat(){
  const container=$('chatMessages');
  container.querySelectorAll('.chat-line').forEach(e=>e.remove());
  $('emptyChat').hidden=messages.length>0;
  messages.forEach(m=>addBubble(m.role,m.content));
}
async function sendChat(){
  const value=$('chatInput').value.trim();
  if(!value||currentJob)return;
  $('chatInput').value='';
  messages.push({role:'user',content:value});messages=messages.slice(-30);persist();
  $('emptyChat').hidden=true; addBubble('user',value);
  const placeholder=addBubble('assistant','모델 준비 중…',true);
  $('sendButton').disabled=true;
  try {
    // Send a small history window; the most recent message is always the user.
    const inputMessages=messages.slice(-17);
    const res=await post('/api/chat',{messages:inputMessages,model:$('chatModel').value,max_tokens:Number($('tokenSlider').value)});
    currentJob={id:res.job_id,type:'chat',placeholder};
    setChatStatus('모델이 답변을 준비하고 있어…');
  }catch(e){
    placeholder.textContent='오류: '+e.message;placeholder.classList.remove('pending');
    $('sendButton').disabled=false;toast(e.message);
  }
}
function setChatStatus(text){
  if(currentJob?.type==='chat'&&currentJob.placeholder){
    currentJob.placeholder.textContent=text;
  }
}
function fillLog(logs){
  const data=logs||[];
  const fingerprint=data.map(x=>x.time+':'+x.message).join('|');
  if(fingerprint===lastLogFingerprint)return;
  lastLogFingerprint=fingerprint;
  const out=$('consoleOutput');out.replaceChildren();
  if(!data.length){out.textContent='> 작업 준비 중';return;}
  data.forEach(entry=>{
    const div=document.createElement('div');
    const stamp=(entry.time||'').split('T').pop()?.slice(0,8)||'--:--:--';
    div.textContent=`[${stamp}]  ${entry.message}`;
    out.appendChild(div);
  });
  out.scrollTop=out.scrollHeight;
}
function renderJob(job){
  const busy=job?.status==='running';
  $('jobStage').textContent=busy?(job.stage||'진행 중'):(job?.status==='error'?'작업 실패':job?.status==='done'?'작업 완료':'대기 중');
  $('jobSubtitle').textContent=busy?'연산량에 따라 시간이 걸릴 수 있어. 다른 작업은 완료 후 가능해.':
    job?.status==='error'?(job.error||'알 수 없는 오류'):
    job?.status==='done'?'작업 결과를 확인하고 새 실험을 시작할 수 있어.':'실험을 시작하면 진행 상황이 여기에 표시돼.';
  $('jobPulse').classList.toggle('busy',busy);
  $('loadingBar').classList.toggle('indeterminate',busy);
  $('loadingBar').style.width=busy?'':job?.status==='done'?'100%':'0%';
  $('consoleStatus').textContent=busy?'RUNNING':job?.status==='done'?'COMPLETE':job?.status==='error'?'ERROR':'IDLE';
  $('runImprove').disabled=busy;
  $('chatModel').disabled=busy;
  $('runEval').disabled=busy;
  $('cancelImprove').hidden=!(busy&&job.type==='improve');
  fillLog(job?.logs||[]);
}
function updateMetrics(result){
  if(!result)return;
  const val=result.validation||result.val;
  const test=result.test;
  if(val){$('valMetric').textContent=(val.accuracy*100).toFixed(1)+'%';$('valFraction').textContent=`${val.correct} / ${val.total} 정답`;}
  if(test){$('testMetric').textContent=(test.accuracy*100).toFixed(1)+'%';$('testFraction').textContent=`${test.correct} / ${test.total} 정답`;}
}
async function poll(){
  try{
    const info=await api('/api/status');
    $('modelLed').classList.toggle('on',info.loaded);
    $('modelState').textContent=info.chat_loaded?'대화 모델 로드 완료':info.research_loaded?'연구 모델 로드 완료':'모델 대기 중';
    $('deviceValue').textContent=info.device==='자동 (Apple Silicon MPS 지원)'?'자동 감지':info.device.toUpperCase();
    const job=info.active||info.last;
    renderJob(job);
    updateAgentMonitor(job, info.autopilot);
    if(!pilotHydrated && info.autopilot){
      const a=info.autopilot;
      $('agentGoal').value=a.goal||'';$('agentModel').value=a.model||'3b';
      $('agentSteps').value=String(a.steps||8);$('pilotEnable').checked=!!a.enabled;
      $('pilotInterval').value=String(a.interval_minutes||30);
      $('pilotMaxDaily').value=String(a.max_daily||3);$('pilotAutoTune').checked=!!a.auto_tune;
      pilotHydrated=true;
    }
    if(job?.status!=='running' && job?.id!==lastAgentRefreshId && ['agent','tune'].includes(job?.type)){
      lastAgentRefreshId=job.id;loadAgentArtifacts();
    }
    if(currentJob&&info.active?.id===currentJob.id){
      if(currentJob.type==='chat')setChatStatus(info.active.stage==='AI가 답변 생성 중'?'응답 생성 중…':info.active.stage+'…');
    }
    if(currentJob&&!info.active&&info.last?.id===currentJob.id){
      const done=info.last;
      if(done.status==='done'){
        if(currentJob.type==='chat'){
          const answer=done.result?.answer||'(빈 응답)';
          currentJob.placeholder.textContent=answer;
          currentJob.placeholder.classList.remove('pending');
          messages.push({role:'assistant',content:answer});persist();
        }else{
          updateMetrics(done.result);loadHistory();
          toast(done.type==='improve'?'자기개선 실험이 종료됐어. 결과를 확인해.':'평가 완료');
        }
      }else{
        if(currentJob.type==='chat'){
          currentJob.placeholder.textContent='오류: '+done.error;
          currentJob.placeholder.classList.remove('pending');
        }
        toast(done.error||'실행 실패');
      }
      lastHandled=currentJob.id;currentJob=null;$('sendButton').disabled=false;
    }
    if(info.last?.id!==lastHandled&&!currentJob&&info.last?.status==='done'){
      if(info.last.type==='improve'||info.last.type==='eval')updateMetrics(info.last.result);
      lastHandled=info.last.id;
    }
  }catch(err){
    $('modelState').textContent='서버 연결 안 됨';
    if(currentJob?.type==='chat')setChatStatus('서버 연결 확인 중…');
  }
}
async function startImprove(){
  if(currentJob)return;
  const data={rounds:Number($('rounds').value),proposals:Number($('proposals').value),
    steps:Number($('steps').value),batch_size:Number($('batchSize').value),
    eval_count:Number($('evalCount').value),oracle_correction:$('oracle').checked};
  try{
    const res=await post('/api/improve',data);
    currentJob={id:res.job_id,type:'improve'};
    toast('실험을 시작했어. 모니터에서 진행 상황을 확인해.');
    poll();
  }catch(e){toast(e.message);}
}
async function startEval(){
  if(currentJob)return;
  try{
    const res=await post('/api/eval',{eval_count:Number($('evalCount').value)});
    currentJob={id:res.job_id,type:'eval'};
    toast('검증을 시작했어.');poll();
  }catch(e){toast(e.message);}
}
function cell(row,text,cls){const el=document.createElement('td');el.textContent=text;if(cls)el.className=cls;row.appendChild(el);return el;}
function formatScore(data){return data&&data.total?`${data.correct} / ${data.total} (${(data.accuracy*100).toFixed(1)}%)`:'—';}
function drawChart(history){
  const area=$('chartArea');area.replaceChildren();
  const points=history.filter(h=>h.candidate?.accuracy!==undefined).map(h=>Number(h.candidate.accuracy));
  if(!points.length){const txt=document.createElement('div');txt.className='no-chart';txt.textContent='아직 표시할 실험 데이터가 없어.';area.appendChild(txt);return;}
  const svgNS='http://www.w3.org/2000/svg';
  const svg=document.createElementNS(svgNS,'svg');svg.setAttribute('viewBox','0 0 720 210');svg.setAttribute('preserveAspectRatio','none');
  function node(name,attrs){const n=document.createElementNS(svgNS,name);Object.entries(attrs).forEach(([k,v])=>n.setAttribute(k,String(v)));svg.appendChild(n);return n;}
  for(let i=0;i<=4;i++){
    const y=15+i*44;
    node('line',{x1:42,y1:y,x2:705,y2:y,stroke:'#2f3a53','stroke-width':'1','stroke-dasharray':'4 5'});
    const t=node('text',{x:3,y:y+4,fill:'#8093af','font-size':11});t.textContent=(100-i*25)+'%';
  }
  const xs=points.map((_,i)=>42+(points.length===1?330:i*663/(points.length-1)));
  const ys=points.map(p=>191-p*176);
  const coords=xs.map((x,i)=>`${x},${ys[i]}`).join(' ');
  node('polyline',{points:coords,fill:'none',stroke:'#8f99ff','stroke-width':3,'stroke-linejoin':'round'});
  xs.forEach((x,i)=>{node('circle',{cx:x,cy:ys[i],r:4,fill:'#b4b9ff',stroke:'#171e30','stroke-width':2});});
  area.appendChild(svg);
}
async function loadHistory(){
  try{
    const data=await api('/api/history');
    const hist=data.history||[];
    $('totalRounds').textContent=hist.length;
    $('acceptedRounds').textContent=hist.filter(h=>h.status==='accepted').length;
    $('rejectedRounds').textContent=hist.filter(h=>h.status==='rejected').length;
    updateMetrics(data.report);
    const body=$('historyRows');body.replaceChildren();
    if(!hist.length){const row=document.createElement('tr');cell(row,'아직 기록이 없어. RSI 연구실에서 첫 실험을 실행해 봐.','table-empty').colSpan=5;body.append(row);}
    hist.slice().reverse().forEach((h,i)=>{
      const row=document.createElement('tr');cell(row,'#'+(hist.length-i));
      cell(row,String(h.proposed_valid_unique??'—'));cell(row,String(h.training_tasks??'—'));
      cell(row,formatScore(h.candidate));
      const td=document.createElement('td');const tag=document.createElement('span');tag.className='status-tag '+(h.status||'');
      tag.textContent=h.status==='accepted'?'채택':h.status==='rejected'?'기각':'학습 데이터 없음';td.appendChild(tag);row.appendChild(td);body.appendChild(row);
    });
    drawChart(hist);
  }catch(e){toast('기록 불러오기 실패: '+e.message);}
}
function init(){
  document.querySelectorAll('[data-page]').forEach(btn=>btn.addEventListener('click',()=>navigate(btn.dataset.page)));
  for(const id of ['rounds','proposals','steps']){
    const input=$(id),el=$(id+'Text');
    const unit=id==='rounds'?' 회':id==='proposals'?' 개':' step';
    input.addEventListener('input',()=>el.textContent=input.value+unit);
  }
  const savedModel=localStorage.getItem(MODEL_STORAGE);
  if(['0.5b','1.5b','3b','coder7b'].includes(savedModel))$('chatModel').value=savedModel;
  function updateModel(){
    const v=$('chatModel').value;
    $('composerModel').textContent='QWEN '+v.toUpperCase();
    $('sideModelName').textContent='대화 모델: Qwen2.5-'+v.toUpperCase();
    localStorage.setItem(MODEL_STORAGE,v);
  }
  $('chatModel').addEventListener('change',()=>{if(currentJob){toast('모델 응답이 완료된 뒤 전환해 주세요.');return;}updateModel();});
  updateModel();
  $('tokenSlider').addEventListener('input',()=>{$('tokenValue').textContent=$('tokenSlider').value;});
  $('chatForm').addEventListener('submit',ev=>{ev.preventDefault();sendChat();});
  $('chatInput').addEventListener('keydown',ev=>{
    if(ev.key==='Enter'&&!ev.shiftKey&&!ev.isComposing){ev.preventDefault();sendChat();}
  });
  document.querySelectorAll('[data-prompt]').forEach(btn=>btn.addEventListener('click',()=>{$('chatInput').value=btn.dataset.prompt;sendChat();}));
  $('clearChat').addEventListener('click',()=>{if(currentJob){toast('응답 생성이 완료된 뒤 초기화할 수 있어.');return;}messages=[];persist();renderChat();});
  $('runImprove').addEventListener('click',startImprove);
  $('runEval').addEventListener('click',startEval);
  $('cancelImprove').addEventListener('click',async()=>{try{const r=await post('/api/cancel',{});toast(r.message);}catch(e){toast(e.message);}});
  $('refreshHistory').addEventListener('click',loadHistory);
  initAgent();
  try{
    const old=JSON.parse(localStorage.getItem(STORAGE)||'[]');
    if(Array.isArray(old))messages=old.filter(m=>['user','assistant'].includes(m.role)&&typeof m.content==='string').slice(-30);
  }catch(_){}
  renderChat();poll();loadHistory();setInterval(poll,1100);
}

// Agent panel: controls are wired to localhost jobs and autopilot scheduler.
function updateAgentMonitor(job, pilot){
  const active=job?.status==='running' && ['agent','tune'].includes(job?.type);
  $('agentStatusBadge').textContent=active?'작업 중':pilot?.enabled?'자동 실행 대기':'대기 중';
  $('agentLive').textContent=active?'RUNNING':job?.type==='agent' && job.status==='error'?'ERROR':'IDLE';
  const details=job?.type==='agent'||job?.type==='tune'?job.logs:[];
  const out=$('agentConsole');out.replaceChildren();
  if(details?.length){details.slice(-35).forEach(x=>{const d=document.createElement('div');d.textContent='['+(x.time||'').slice(11,19)+'] '+x.message;out.appendChild(d);});}
  else out.textContent='> 에이전트는 작업공간의 파일에만 접근할 수 있어.';
  if(pilot){$('pilotState').textContent=pilot.enabled?`켜짐 · 오늘 ${pilot.today_count}/${pilot.max_daily}회 · ${pilot.interval_minutes}분 간격`:'자동 실행 꺼짐';}
  $('agentStart').disabled=active||job?.status==='running';
  $('agentTune').disabled=active||job?.status==='running';
  $('agentStop').disabled=!active;
  if(job?.type==='agent'&&job?.status==='done'&&job.result?.summary){$('agentSummary').textContent=job.result.summary;}
  if(job?.type==='agent'&&job.status==='error')$('agentSummary').textContent='실패: '+job.error;
}
async function loadAgentArtifacts(){
  try{
    const [files, history]=await Promise.all([api('/api/agent/files'),api('/api/agent/history')]);
    const root=$('agentFiles');root.replaceChildren();
    if(!files.files.length)root.textContent='작업 파일 없음. 첫 목표를 실행해봐.';
    files.files.forEach(item=>{
      const line=document.createElement('div');line.className='agent-file-item';
      const btn=document.createElement('button');btn.className='agent-file-btn';btn.type='button';btn.textContent=item.path;
      btn.addEventListener('click',async()=>{
        try{const file=await api('/api/agent/file?path='+encodeURIComponent(item.path));$('agentFilePreview').textContent=file.content;}
        catch(e){toast(e.message);}
      });
      const size=document.createElement('small');size.textContent=item.bytes+' bytes';
      line.append(btn,size);root.appendChild(line);
    });
    const latest=history.entries?.at(-1);
    if(latest)$('agentSummary').textContent=`${latest.summary} (수정 ${latest.changes}개 · ${latest.status})`;
  }catch(e){$('agentSummary').textContent='기록 로딩 실패: '+e.message;}
}
function agentPayload(){return {goal:$('agentGoal').value.trim(),model:$('agentModel').value,steps:Number($('agentSteps').value)};}
function initAgent(){
  document.querySelectorAll('[data-agent-example]').forEach(btn=>btn.addEventListener('click',()=>{$('agentGoal').value=btn.dataset.agentExample;}));
  $('agentStart').addEventListener('click',async()=>{try{await post('/api/agent/start',agentPayload());toast('에이전트가 작업을 시작했어.');poll();}catch(e){toast(e.message);}});
  $('agentTune').addEventListener('click',async()=>{try{await post('/api/agent/tune',{model:$('agentModel').value});toast('전략 검증 실행 중');poll();}catch(e){toast(e.message);}});
  $('agentStop').addEventListener('click',async()=>{try{const r=await post('/api/cancel',{});toast(r.message);}catch(e){toast(e.message);}});
  $('pilotSave').addEventListener('click',async()=>{
    try{const val={...agentPayload(),enabled:$('pilotEnable').checked,interval_minutes:Number($('pilotInterval').value),max_daily:Number($('pilotMaxDaily').value),auto_tune:$('pilotAutoTune').checked};
      await post('/api/agent/autopilot',val);toast(val.enabled?'자동 실행 설정 저장됨':'자동 실행 꺼짐');poll();
    }catch(e){toast(e.message);}
  });
  $('agentRefresh').addEventListener('click',loadAgentArtifacts);
  loadAgentArtifacts();
}

document.addEventListener('DOMContentLoaded',init);

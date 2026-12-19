// @ts-nocheck
/**
 * KNU LINK · native iOS / Android prototype
 * Server protocol: the original KNU LINK aiohttp WebSocket server.
 * No institution verification: all accounts are temporary, unverified demo identities.
 */
import React, {useEffect, useRef, useState} from 'react';
import {
  Alert, AppState, KeyboardAvoidingView, Platform, SafeAreaView, ScrollView,
  StatusBar, StyleSheet, Text, TextInput, TouchableOpacity, View,
} from 'react-native';
import {
  mediaDevices, MediaStream, RTCIceCandidate, RTCPeerConnection,
  RTCSessionDescription, RTCView,
} from 'react-native-webrtc';

const C = {
  bg:'#081321', pane:'#12243A', pane2:'#182D46', edge:'#29405A',
  ink:'#F2FAFF', muted:'#9CB1C6', mint:'#62E9C7', blue:'#8EABFF',
  violet:'#B79EFF', orange:'#FFB77F', red:'#FF9299',
};
const MODES = [
  {id:'friend', icon:'☻', title:'친구 만들기', desc:'모르는 학과의 새로운 친구', color:C.mint},
  {id:'date', icon:'♡', title:'설레는 만남', desc:'부담 없는 3분 소개팅', color:C.orange},
  {id:'random', icon:'✦', title:'랜덤 토크', desc:'누구와도 가벼운 대화', color:C.blue},
  {id:'connect', icon:'⌁', title:'인맥 · 팀원', desc:'프로젝트와 스터디 동료', color:C.violet},
];
const INTERESTS=['게임','음악','영화','운동','독서','개발','여행','카페','창업','공부','사진','디자인'];
const REPORTS=[
  {id:'harassment',label:'괴롭힘 / 폭언'},
  {id:'sexual',label:'부적절한 성적 행위'},
  {id:'spam',label:'광고 / 스팸'},
  {id:'hate',label:'차별 / 혐오'},
  {id:'other',label:'기타'},
];

function Pill({children,color=C.mint,onPress,selected=false}){
  return <TouchableOpacity disabled={!onPress} onPress={onPress}
    style={[styles.pill,{borderColor:selected?color:C.edge,backgroundColor:selected?color+'20':C.pane}]}>
    <Text style={[styles.pillText,{color:selected?color:C.muted}]}>{children}</Text>
  </TouchableOpacity>;
}
function Button({title,onPress,ghost=false,danger=false,disabled=false,small=false}){
  return <TouchableOpacity onPress={onPress} disabled={disabled}
    style={[styles.button,small&&styles.buttonSmall,
      ghost?styles.ghostButton:danger?styles.dangerButton:styles.primaryButton,
      disabled&&{opacity:0.4}]}>
    <Text style={[styles.buttonText,ghost&&{color:C.ink},danger&&{color:C.red}]}>{title}</Text>
  </TouchableOpacity>;
}
function SectionTitle({eyebrow,title,caption}){
  return <View style={{marginBottom:15}}>
    <Text style={styles.eyebrow}>{eyebrow}</Text>
    <Text style={styles.h2}>{title}</Text>
    {!!caption&&<Text style={[styles.muted,{marginTop:6,lineHeight:20}]}>{caption}</Text>}
  </View>;
}
function Avatar({name,size=54,color=C.mint}){
  return <View style={{width:size,height:size,borderRadius:size/2,backgroundColor:color+'22',
    borderWidth:1,borderColor:color+'66',justifyContent:'center',alignItems:'center'}}>
    <Text style={{color,fontSize:size*.4,fontWeight:'800'}}>{(name||'?').slice(0,1).toUpperCase()}</Text>
  </View>;
}
const niceTime = iso => {
  try {return new Date(iso||Date.now()).toLocaleTimeString('ko-KR',{hour:'2-digit',minute:'2-digit'});}catch{return '';}
};

export default function App(){
  const [serverUrl,setServerUrl]=useState('');
  const [editingUrl,setEditingUrl]=useState('');
  const [online,setOnline]=useState(false);
  const [onlineCount,setOnlineCount]=useState(0);
  const [queueCount,setQueueCount]=useState(0);
  const [stage,setStage]=useState('home'); // home | searching | call | settings
  const [nickname,setNickname]=useState('');
  const [mode,setMode]=useState('friend');
  const [interests,setInterests]=useState([]);
  const [adultConfirmed,setAdultConfirmed]=useState(false);
  const [partner,setPartner]=useState(null);
  const [message,setMessage]=useState('');
  const [chat,setChat]=useState([]);
  const [seconds,setSeconds]=useState(0);
  const [audioReady,setAudioReady]=useState(false);
  const [peerAudioReady,setPeerAudioReady]=useState(false);
  const [cameraMine,setCameraMine]=useState(false);
  const [cameraPeer,setCameraPeer]=useState(false);
  const [friendPending,setFriendPending]=useState(false);
  const [friendMatched,setFriendMatched]=useState(false);
  const [friendRequestedByPeer,setFriendRequestedByPeer]=useState(false);
  const [remoteUrl,setRemoteUrl]=useState(null);
  const [localUrl,setLocalUrl]=useState(null);
  const [callStatus,setCallStatus]=useState('텍스트로 대화하거나 마이크를 연결해 보세요');
  const [toast,setToast]=useState('');
  const [reportOpen,setReportOpen]=useState(false);

  const socket=useRef(null);
  const stageRef=useRef('home');
  const serverRef=useRef('');
  const currentMode=useRef('friend');
  const adultRef=useRef(false);
  const rt=useRef({pc:null,local:null,remote:null,videoTrack:null,token:0,
    initiator:false,audio:false,peerAudio:false,camMine:false,camPeer:false,
    ice:[],makingOffer:false,pending:false,matchId:null});
  const chatScroll=useRef(null);
  const timerStarted=useRef(null);
  const toastTimer=useRef(null);

  function changeStage(next){stageRef.current=next;setStage(next);}
  function showToast(text){setToast(text);if(toastTimer.current)clearTimeout(toastTimer.current);
    toastTimer.current=setTimeout(()=>setToast(''),4400);}
  function send(type,other={}){
    const ws=socket.current;
    if(!ws||ws.readyState!==WebSocket.OPEN){showToast('매칭 서버에 먼저 연결해 주세요.');return false;}
    ws.send(JSON.stringify({type,...other}));return true;
  }
  function addSystem(text){setChat(prev=>[...prev,{id:String(Date.now())+Math.random(),kind:'system',text}]);}
  function addText(text,mine,sentAt){setChat(prev=>[...prev,{id:String(Date.now())+Math.random(),kind:mine?'mine':'theirs',text,sentAt}]);}

  function stopCall(){
    const r=rt.current;
    r.token++;
    if(r.pc){try{r.pc.onnegotiationneeded=null;r.pc.close();}catch{} r.pc=null;}
    if(r.videoTrack){try{r.videoTrack.stop();}catch{} r.videoTrack=null;}
    if(r.local){try{r.local.getTracks().forEach(t=>t.stop());}catch{} r.local=null;}
    r.remote=null;r.ice=[];r.makingOffer=false;r.pending=false;
    r.audio=false;r.peerAudio=false;r.camMine=false;r.camPeer=false;r.matchId=null;
    setAudioReady(false);setPeerAudioReady(false);setCameraMine(false);setCameraPeer(false);
    setRemoteUrl(null);setLocalUrl(null);setPartner(null);setFriendPending(false);
    setFriendMatched(false);setFriendRequestedByPeer(false);setChat([]);
    setCallStatus('텍스트로 대화하거나 마이크를 연결해 보세요');
    timerStarted.current=null;setSeconds(0);
  }

  function teardownConnection(){
    if(socket.current){try{socket.current.close();}catch{}socket.current=null;}
    setOnline(false);setOnlineCount(0);setQueueCount(0);
    stopCall();changeStage('home');
  }
  function connectUrl(raw){
    const clean=raw.trim().replace(/\/+$/,'');
    if(!/^wss?:\/\/[\w.\-:[\]]+(?::\d+)?(?:\/ws)?$/.test(clean)){
      showToast('ws://192.168.x.x:8765/ws 형식으로 입력해 주세요.');return;
    }
    const url=clean.endsWith('/ws')?clean:clean+'/ws';
    teardownConnection();serverRef.current=url;setServerUrl(url);setEditingUrl(url);
    let ws;
    try{
      // React Native supports custom handshake headers on its native WebSocket.
      // Browser connections remain protected by server.py's same-origin check.
      const origin=url.replace(/^ws:/,'http:').replace(/^wss:/,'https:').replace(/\/ws$/,'');
      ws=new WebSocket(url,undefined,{headers:{Origin:origin}});
    }catch(e){showToast('서버 주소를 확인해 주세요.');return;}
    socket.current=ws;
    ws.onopen=()=>{if(socket.current!==ws)return;setOnline(true);showToast('서버에 연결됐어요!');changeStage('home');};
    ws.onclose=()=>{
      if(socket.current!==ws)return;
      setOnline(false);stopCall();changeStage('home');
      showToast('연결이 종료됐어요. 설정에서 다시 연결해 주세요.');
    };
    ws.onerror=()=>{if(socket.current===ws)showToast('서버 접속에 실패했어요. Wi-Fi와 IP를 확인해 주세요.');};
    ws.onmessage=event=>{
      if(socket.current!==ws)return;
      try{handleServer(JSON.parse(event.data)).catch(e=>{console.warn('server handling',e);showToast('통화 신호 처리 중 오류가 발생했어요.');});}
      catch(e){console.warn('Invalid server message',e);}
    };
    showToast('서버 연결 시도 중…');
  }

  async function getOrCreatePeer(){
    const r=rt.current;if(r.pc)return r.pc;
    if(!r.audio||!r.local)throw new Error('마이크 사용에 동의하지 않았습니다.');
    const pc=new RTCPeerConnection({iceServers:[
      {urls:'stun:stun.l.google.com:19302'},
      {urls:'stun:stun1.l.google.com:19302'},
    ]});
    r.pc=pc;r.remote=new MediaStream();
    for(const track of r.local.getAudioTracks())pc.addTrack(track,r.local);
    if(r.videoTrack)pc.addTrack(r.videoTrack,r.local);
    pc.onicecandidate=e=>{
      if(e.candidate)send('signal',{signal:{kind:'candidate',candidate:
        typeof e.candidate.toJSON==='function'?e.candidate.toJSON():e.candidate}});
    };
    pc.ontrack=e=>{
      if(rt.current.pc!==pc)return;
      const incoming=e.streams&&e.streams[0];
      if(incoming){rt.current.remote=incoming;setRemoteUrl(incoming.toURL());}
      else if(e.track){
        const stream=rt.current.remote||new MediaStream();
        if(!stream.getTracks().some(t=>t.id===e.track.id))stream.addTrack(e.track);
        rt.current.remote=stream;setRemoteUrl(stream.toURL());
      }
    };
    pc.onconnectionstatechange=()=>{
      if(rt.current.pc!==pc)return;
      if(pc.connectionState==='connected')setCallStatus('음성통화 연결됨 · 서로 동의하면 영상도 가능해요');
      if(pc.connectionState==='failed')setCallStatus('통화 연결 실패 · 다른 네트워크는 TURN 서버가 필요할 수 있어요');
      if(pc.connectionState==='disconnected')setCallStatus('음성 연결이 일시 중단됐어요');
    };
    pc.onsignalingstatechange=()=>{
      if(pc.signalingState==='stable'&&rt.current.pending&&rt.current.initiator){
        rt.current.pending=false;negotiate();
      }
    };
    pc.onnegotiationneeded=()=>{
      if(rt.current.initiator)negotiate();
      else if(rt.current.pc===pc)send('signal',{signal:{kind:'renegotiate'}});
    };
    return pc;
  }
  async function negotiate(){
    const r=rt.current,pc=r.pc;
    if(!pc||!r.initiator||stageRef.current!=='call')return;
    if(r.makingOffer||pc.signalingState!=='stable'){r.pending=true;return;}
    r.makingOffer=true;
    try{
      const offer=await pc.createOffer();await pc.setLocalDescription(offer);
      if(r.pc===pc)send('signal',{signal:{kind:'offer',sdp:{type:pc.localDescription.type,sdp:pc.localDescription.sdp}}});
    }catch(e){console.warn('offer error',e);showToast('음성/영상 협상에 실패했어요.');}
    finally{r.makingOffer=false;}
  }
  async function flushIce(){
    const r=rt.current;if(!r.pc?.remoteDescription)return;
    while(r.ice.length){const c=r.ice.shift();try{await r.pc.addIceCandidate(new RTCIceCandidate(c));}catch(e){console.warn('ICE issue',e);}}
  }
  async function onSignal(signal){
    if(stageRef.current!=='call'||!signal)return;
    const r=rt.current;
    if(signal.kind==='renegotiate'){if(r.initiator&&r.pc)await negotiate();return;}
    if(signal.kind==='candidate'){
      if(!signal.candidate)return;
      if(!r.pc?.remoteDescription)r.ice.push(signal.candidate);
      else try{await r.pc.addIceCandidate(new RTCIceCandidate(signal.candidate));}catch(e){console.warn('ICE',e);}
      return;
    }
    if(signal.kind==='offer'){
      const pc=await getOrCreatePeer();
      await pc.setRemoteDescription(new RTCSessionDescription(signal.sdp));
      await flushIce();
      const answer=await pc.createAnswer();await pc.setLocalDescription(answer);
      send('signal',{signal:{kind:'answer',sdp:{type:pc.localDescription.type,sdp:pc.localDescription.sdp}}});
    }else if(signal.kind==='answer'){
      if(!r.pc)return;
      await r.pc.setRemoteDescription(new RTCSessionDescription(signal.sdp));
      await flushIce();
      if(r.pending){r.pending=false;await negotiate();}
    }
  }
  async function syncVideo(){
    const r=rt.current,token=r.token;
    if(stageRef.current!=='call')return;
    if(!(r.camMine&&r.camPeer)){
      if(r.videoTrack){
        const track=r.videoTrack;r.videoTrack=null;
        if(r.pc){const s=r.pc.getSenders().find(x=>x.track===track);if(s)r.pc.removeTrack(s);}
        try{r.local?.removeTrack(track);track.stop();}catch{}
      }
      setLocalUrl(null);
      return;
    }
    if(r.videoTrack)return;
    try{
      const captured=await mediaDevices.getUserMedia({audio:false,video:{facingMode:'user',width:640,height:480}});
      const track=captured.getVideoTracks()[0];
      if(token!==rt.current.token||!r.camMine||!r.camPeer||stageRef.current!=='call'){
        captured.getTracks().forEach(x=>x.stop());return;
      }
      r.videoTrack=track;
      if(!r.local)r.local=new MediaStream();
      r.local.addTrack(track);
      setLocalUrl(r.local.toURL());
      if(r.pc)r.pc.addTrack(track,r.local);
      track.onended=()=>{if(r.videoTrack===track)send('camera-intent',{enabled:false});};
    }catch(e){console.warn('camera error',e);showToast('카메라 권한을 확인해 주세요. 음성·채팅은 계속 사용할 수 있어요.');send('camera-intent',{enabled:false});}
  }

  async function handleServer(m){
    if(!m||typeof m.type!=='string')return;
    switch(m.type){
      case 'hello':break;
      case 'stats':setOnlineCount(m.online||0);setQueueCount(m.queues?.[currentMode.current]||0);break;
      case 'searching':changeStage('searching');break;
      case 'paired':
        stopCall();rt.current.initiator=!!m.initiator;rt.current.matchId=m.matchId;
        setPartner(m.partner||{name:'익명 학생',interests:[]});
        setChat([{id:'intro',kind:'system',text:'새로운 학생과 연결됐어요. 예의를 지켜 대화해 주세요.'}]);
        setCallStatus('서로 마이크에 동의하면 통화할 수 있어요');
        timerStarted.current=Date.now();setSeconds(0);changeStage('call');
        showToast('매칭 성공! 3분 동안 편하게 대화해 보세요.');break;
      case 'idle':stopCall();changeStage('home');break;
      case 'peer-left':stopCall();changeStage('home');showToast(m.message||'상대방이 떠났어요.');break;
      case 'blocked':case 'reported':stopCall();changeStage('home');showToast(m.message||'처리됐어요.');break;
      case 'chat':if(stageRef.current==='call')addText(m.message,false,m.sentAt);break;
      case 'audio-status':
        rt.current.audio=!!m.mine;rt.current.peerAudio=!!m.peer;
        setAudioReady(!!m.mine);setPeerAudioReady(!!m.peer);
        if(m.mine&&m.peer){setCallStatus('음성 통화를 연결하고 있어요…');if(rt.current.initiator)await getOrCreatePeer();}
        else setCallStatus(m.mine?'상대방의 음성 동의를 기다리는 중…':'상대방이 마이크 연결에 동의했어요.');
        break;
      case 'camera-status':
        rt.current.camMine=!!m.mine;rt.current.camPeer=!!m.peer;
        setCameraMine(!!m.mine);setCameraPeer(!!m.peer);
        await syncVideo();break;
      case 'signal':await onSignal(m.signal);break;
      case 'friend-pending':setFriendPending(true);break;
      case 'friend-requested':setFriendRequestedByPeer(true);showToast('상대방에게서 친구 신청이 왔어요!');break;
      case 'friend-match':setFriendMatched(true);addSystem('♥ 서로 친구가 되기로 했어요! (재연결·친구목록은 아직 미구현)');showToast('서로 친구 신청에 동의했어요!');break;
      case 'error':showToast(m.message||'서버 오류가 발생했어요.');break;
    }
  }

  async function allowAudio(){
    const r=rt.current,token=r.token;
    if(stageRef.current!=='call'||r.audio||r.local)return;
    try{
      const stream=await mediaDevices.getUserMedia({audio:{echoCancellation:true,noiseSuppression:true},video:false});
      if(token!==rt.current.token||stageRef.current!=='call'){
        stream.getTracks().forEach(t=>t.stop());return;
      }
      r.local=stream;r.audio=true;setAudioReady(true);
      setCallStatus('상대방도 마이크 연결에 동의하면 통화가 시작돼요.');
      send('audio-ready');
    }catch(e){console.warn('mic error',e);showToast('마이크 권한이 필요해요. 휴대폰 설정에서 허용해 주세요.');}
  }
  function startSearch(){
    if(!online){showToast('먼저 설정에서 서버에 연결해 주세요.');changeStage('settings');return;}
    if(nickname.trim().length<2){showToast('닉네임을 2글자 이상 입력해 주세요.');return;}
    if(mode==='date'&&!adultConfirmed){showToast('소개팅 모드는 성인 본인확인이 필요해요. 데모는 자기신고만 지원합니다.');return;}
    currentMode.current=mode;adultRef.current=adultConfirmed;
    if(send('search',{mode,name:nickname.trim(),interests,adultConfirmed}))changeStage('searching');
  }
  function cancel(){send('cancel');stopCall();changeStage('home');}
  function next(){stopCall();changeStage('searching');send('next',{adultConfirmed:adultRef.current});}
  function sendChat(){
    const text=message.trim().slice(0,1000);
    if(!text)return;
    if(send('chat',{message:text})){addText(text,true);setMessage('');}
  }
  function block(){Alert.alert('상대방 차단','현재 연결을 종료하고 이번 접속에서는 다시 매칭되지 않도록 할까요?',[
    {text:'취소',style:'cancel'},
    {text:'차단',style:'destructive',onPress:()=>{send('block');stopCall();changeStage('home');}},
  ]);}
  function report(reason){
    setReportOpen(false);
    Alert.alert('신고 접수','신고 후 현재 연결이 종료됩니다. 서버의 로컬 파일에 접수되며 관리자가 자동 처리하지는 않습니다.',[
      {text:'취소',style:'cancel'},
      {text:'신고',style:'destructive',onPress:()=>{send('report',{reason});stopCall();changeStage('home');}},
    ]);
  }

  useEffect(()=>{
    const interval=setInterval(()=>{
      if(stageRef.current==='call'&&timerStarted.current){
        setSeconds(Math.floor((Date.now()-timerStarted.current)/1000));
      }
    },1000);
    const sub=AppState.addEventListener('change',state=>{
      if(state!=='active'&&stageRef.current==='call'){
        // In-call media in the background requires additional OS-specific handling.
      }
    });
    return ()=>{clearInterval(interval);sub.remove();
      try{socket.current?.close();}catch{}
      if(rt.current.pc)try{rt.current.pc.close();}catch{}
      rt.current.local?.getTracks()?.forEach(t=>t.stop());
      if(toastTimer.current)clearTimeout(toastTimer.current);
    };
  },[]);

  const current=MODES.find(m=>m.id===mode)||MODES[0];
  const remoteVideoOn=!!(cameraMine&&cameraPeer&&remoteUrl);
  const mins=String(Math.floor(seconds/60)).padStart(2,'0');
  const secs=String(seconds%60).padStart(2,'0');
  const common=(partner?.interests||[]).filter(x=>interests.includes(x));

  return <SafeAreaView style={styles.root}>
    <StatusBar barStyle="light-content" backgroundColor={C.bg}/>
    <View style={styles.topBar}>
      <TouchableOpacity onPress={()=>stage==='settings'?changeStage('home'):stage==='home'?changeStage('settings'):null}
        style={{flexDirection:'row',alignItems:'center',gap:8}}>
        <View style={styles.logo}><Text style={styles.logoText}>K</Text></View>
        <View><Text style={styles.brand}>KNU <Text style={{color:C.mint}}>LINK</Text></Text>
          <Text style={styles.brandSub}>같은 캠퍼스, 새로운 연결.</Text></View>
      </TouchableOpacity>
      <TouchableOpacity onPress={()=>{if(stage==='call'||stage==='searching')showToast('현재 매칭을 종료한 뒤 서버 설정을 변경해 주세요.');else changeStage('settings');}} style={[styles.connection,{borderColor:online?C.mint+'66':C.edge}]}>
        <View style={[styles.dot,{backgroundColor:online?C.mint:C.red}]}/>
        <Text style={[styles.connectionText,{color:online?C.mint:C.muted}]}>{online?'연결됨':'서버 설정'}</Text>
      </TouchableOpacity>
    </View>

    {stage==='home'&&<ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={styles.scrollContent}>
      <View style={styles.hero}>
        <Text style={styles.heroLabel}>KNU SOCIAL NETWORK · BETA</Text>
        <Text style={styles.heroTitle}>캠퍼스의 낯선 사람,{'\n'}<Text style={{color:C.mint}}>오늘의 새로운 인연.</Text></Text>
        <Text style={styles.heroDesc}>학과도 시간표도 달랐던 우리가, 단 3분의 대화로 연결되는 순간.</Text>
        <View style={styles.heroStats}>
          <Text style={styles.heroStat}>●  {online?`${onlineCount}명 접속 중`:'오프라인 상태'}</Text>
          <Text style={styles.heroStat}>   ·   현재 대기 {online?queueCount:0}명</Text>
        </View>
      </View>
      <SectionTitle eyebrow="STEP 01" title="어떤 만남을 원해?" caption="상대방도 같은 목적을 선택해야 매칭돼요."/>
      <View style={styles.modeGrid}>
        {MODES.map(m=><TouchableOpacity key={m.id} onPress={()=>{setMode(m.id);currentMode.current=m.id;}}
          style={[styles.modeCard,mode===m.id&&{borderColor:m.color,backgroundColor:m.color+'15'}]}>
          <View style={[styles.modeIcon,{backgroundColor:m.color+'1F'}]}><Text style={[styles.modeSymbol,{color:m.color}]}>{m.icon}</Text></View>
          <Text style={styles.modeTitle}>{m.title}</Text><Text style={styles.modeDesc}>{m.desc}</Text>
          <View style={[styles.selectionDot,{backgroundColor:mode===m.id?m.color:C.edge}]}/>
        </TouchableOpacity>)}
      </View>
      <View style={styles.formCard}>
        <SectionTitle eyebrow="STEP 02" title="나에 대해 알려줘" caption="학교 인증이 없는 데모입니다. 개인 연락처를 입력하지 마세요."/>
        <Text style={styles.fieldTitle}>닉네임</Text>
        <TextInput style={styles.input} placeholder="2~24자 닉네임" placeholderTextColor="#7188A0"
          value={nickname} onChangeText={setNickname} maxLength={24} autoCorrect={false}/>
        <Text style={[styles.fieldTitle,{marginTop:20}]}>관심사 <Text style={styles.fieldHint}>최대 5개</Text></Text>
        <View style={styles.tags}>{INTERESTS.map(t=><Pill key={t} selected={interests.includes(t)} onPress={()=>{
          if(interests.includes(t))setInterests(v=>v.filter(x=>x!==t));
          else if(interests.length<5)setInterests(v=>[...v,t]);
          else showToast('관심사는 5개까지만 선택할 수 있어요.');
        }}>{t}</Pill>)}</View>
        {mode==='date'&&<TouchableOpacity onPress={()=>setAdultConfirmed(v=>!v)} style={styles.confirm}>
          <Text style={{color:adultConfirmed?C.mint:C.muted,fontSize:23}}>{adultConfirmed?'☑':'☐'}</Text>
          <Text style={{color:C.ink,flex:1,fontSize:13,lineHeight:19}}>만 19세 이상이며, 이 모드의 참여 조건을 확인했습니다. (데모 자기신고)</Text>
        </TouchableOpacity>}
        <Button title={online?'매칭 시작하기   →':'서버 연결하고 시작하기   →'} onPress={startSearch}/>
      </View>
      <Text style={styles.footer}>경북대학교 공식 서비스가 아닙니다.\n학적·연령 인증과 관리자 심사는 구현되지 않은 테스트 앱입니다.</Text>
    </ScrollView>}

    {stage==='settings'&&<ScrollView contentContainerStyle={styles.scrollContent} keyboardShouldPersistTaps="handled">
      <SectionTitle eyebrow="CONNECTION" title="매칭 서버 연결" caption="Mac과 휴대폰이 같은 Wi-Fi에 있어야 합니다. PC에서 테스트 서버를 먼저 실행하세요."/>
      <View style={styles.formCard}>
        <Text style={styles.fieldTitle}>서버 WebSocket 주소</Text>
        <TextInput style={styles.input} autoCapitalize="none" autoCorrect={false} keyboardType="url"
          placeholder="ws://192.168.0.10:8765/ws" placeholderTextColor="#7188A0"
          value={editingUrl} onChangeText={setEditingUrl}/>
        <Text style={[styles.muted,{lineHeight:21,marginBottom:18}]}>Mac 터미널에서 `ipconfig getifaddr en0` 명령으로 Wi-Fi IP를 확인하세요. 127.0.0.1이나 localhost는 휴대폰에서 Mac을 가리키지 않습니다.</Text>
        <Button title={online?'서버 다시 연결':'서버에 연결'} onPress={()=>connectUrl(editingUrl)}/>
        {!!serverUrl&&<Text selectable style={[styles.muted,{marginTop:12}]}>현재 주소: {serverUrl}</Text>}
      </View>
      <View style={[styles.formCard,{marginTop:14}]}>
        <Text style={styles.cardHeading}>테스트 방법</Text>
        {['Mac에서 server/start-lan.command 실행','휴대폰 2대에 개발용 앱 설치','두 휴대폰에서 위 주소로 접속','같은 모드 선택 후 매칭 시작','양쪽에서 마이크 허용, 카메라는 서로 동의 후 사용'].map((step,i)=><View key={i} style={styles.stepRow}>
          <View style={styles.stepNumber}><Text style={{color:C.mint,fontWeight:'800'}}>{i+1}</Text></View>
          <Text style={[styles.muted,{flex:1,lineHeight:20}]}>{step}</Text>
        </View>)}
      </View>
      <Button title="←  홈으로 돌아가기" ghost onPress={()=>changeStage('home')}/>
      <Text style={styles.footer}>이 버전은 개발용 LAN 서버에 평문 ws://로 접속합니다. 외부 공개 시 HTTPS/WSS, 인증·신고 운영 및 TURN 서버가 필요합니다.</Text>
    </ScrollView>}

    {stage==='searching'&&<View style={styles.searchPage}>
      <View style={styles.searchAura}><View style={styles.searchInner}><Text style={{color:C.mint,fontSize:62}}>⌁</Text></View></View>
      <Text style={[styles.eyebrow,{textAlign:'center'}]}>NOW MATCHING</Text>
      <Text style={[styles.h2,{textAlign:'center',fontSize:27,marginTop:12}]}>새로운 인연을 찾는 중</Text>
      <Text style={[styles.muted,{textAlign:'center',marginTop:12,lineHeight:22}]}>{(MODES.find(x=>x.id===currentMode.current)||MODES[0]).title} 모드의 다른 학생을 기다리고 있어요.\n상대가 접속하면 자동으로 연결됩니다.</Text>
      <Text style={{color:C.mint,marginTop:22,fontWeight:'800'}}>●   온라인 {onlineCount}명</Text>
      <View style={{width:'100%',marginTop:35}}><Button ghost title="매칭 취소" onPress={cancel}/></View>
      <Text style={styles.footer}>개발 서버에는 테스트 계정만 있습니다.\n매칭 상대가 없으면 계속 대기합니다.</Text>
    </View>}

    {stage==='call'&&<KeyboardAvoidingView style={{flex:1}} behavior={Platform.OS==='ios'?'padding':undefined}>
      <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={styles.callContent} ref={chatScroll}>
        <View style={styles.matchTop}>
          <View><Text style={styles.eyebrow}>CONNECTED · {currentMode.current.toUpperCase()}</Text>
            <Text style={styles.h2}>{partner?.name||'익명 학생'}님과 대화</Text></View>
          <Text style={styles.timer}>{mins}:{secs}</Text>
        </View>
        <View style={styles.videoCard}>
          {remoteVideoOn?<RTCView streamURL={remoteUrl} style={styles.remoteVideo} objectFit="cover"/>:
            <View style={styles.videoPlaceholder}><Avatar name={partner?.name} size={85} color={C.violet}/>
              <Text style={{color:C.ink,fontWeight:'700',marginTop:14}}>{partner?.name||'상대방'}</Text>
              <Text style={[styles.muted,{marginTop:6,textAlign:'center'}]}>{cameraMine&&!cameraPeer?'상대방의 카메라 동의를 기다리는 중':peerAudioReady?'상대방이 음성 연결을 허용했어요':'먼저 채팅으로 인사해 보세요'}</Text>
            </View>}
          {cameraMine&&cameraPeer&&localUrl&&<RTCView streamURL={localUrl} style={styles.localVideo} objectFit="cover" mirror/>}
          <View style={styles.videoStatus}><Text style={{color:C.ink,fontSize:11}}>●  {audioReady&&peerAudioReady?'음성 연결 시도 중 / 연결됨':'음성 연결 대기'}</Text></View>
        </View>
        <Text style={[styles.muted,{fontSize:12,lineHeight:18,marginVertical:12}]}>{callStatus}</Text>
        <View style={styles.controls}>
          <TouchableOpacity style={[styles.control,{borderColor:audioReady?C.mint:C.edge}]} onPress={allowAudio} disabled={audioReady}>
            <Text style={styles.controlIcon}>◉</Text><Text style={[styles.controlLabel,{color:audioReady?C.mint:C.ink}]}>{audioReady?'마이크 허용됨':'음성 연결'}</Text>
          </TouchableOpacity>
          <TouchableOpacity style={[styles.control,{borderColor:cameraMine?C.mint:C.edge,opacity:audioReady&&peerAudioReady?1:.4}]}
            disabled={!(audioReady&&peerAudioReady)} onPress={()=>send('camera-intent',{enabled:!cameraMine})}>
            <Text style={styles.controlIcon}>▣</Text><Text style={[styles.controlLabel,{color:cameraMine?C.mint:C.ink}]}>{cameraMine?'카메라 취소':'영상 동의'}</Text>
          </TouchableOpacity>
          <TouchableOpacity style={[styles.control,{borderColor:friendMatched?C.mint:friendPending?C.violet:C.edge}]}
            disabled={friendPending||friendMatched} onPress={()=>send('friend-request')}>
            <Text style={styles.controlIcon}>♡</Text><Text style={[styles.controlLabel,{color:friendMatched?C.mint:C.ink}]}>{friendMatched?'친구 성립':friendPending?'신청 완료':friendRequestedByPeer?'친구 수락':'친구 신청'}</Text>
          </TouchableOpacity>
        </View>
        {!!common.length&&<Text style={{color:C.mint,fontSize:12,marginTop:16}}>✦  공통 관심사  {common.join(' · ')}</Text>}
        <View style={styles.chatCard}>
          <View style={styles.chatHeading}><Text style={styles.cardHeading}>대화</Text><Text style={styles.muted}>상대방을 존중해 주세요.</Text></View>
          {chat.map(x=>x.kind==='system'?<Text key={x.id} style={styles.systemBubble}>{x.text}</Text>:
            <View key={x.id} style={[styles.bubble,x.kind==='mine'?styles.bubbleMine:styles.bubbleOther]}>
              <Text style={{color:x.kind==='mine'?C.bg:C.ink,lineHeight:20}}>{x.text}</Text>
              <Text style={{fontSize:10,color:x.kind==='mine'?'#345C59':C.muted,marginTop:4}}>{niceTime(x.sentAt)}</Text>
            </View>)}
        </View>
        <View style={styles.callActions}>
          <TouchableOpacity style={styles.miniAction} onPress={next}><Text style={styles.miniActionText}>⤨  다음 사람</Text></TouchableOpacity>
          <TouchableOpacity style={styles.miniAction} onPress={()=>setReportOpen(v=>!v)}><Text style={styles.miniActionText}>⚑  신고</Text></TouchableOpacity>
          <TouchableOpacity style={styles.miniAction} onPress={block}><Text style={[styles.miniActionText,{color:C.red}]}>⊘  차단</Text></TouchableOpacity>
        </View>
        {reportOpen&&<View style={styles.reportBox}><Text style={styles.cardHeading}>신고 사유 선택</Text>
          {REPORTS.map(o=><TouchableOpacity style={styles.reportItem} onPress={()=>report(o.id)} key={o.id}><Text style={{color:C.ink}}>{o.label}</Text><Text style={{color:C.muted}}>›</Text></TouchableOpacity>)}
          <Button title="닫기" ghost small onPress={()=>setReportOpen(false)}/>
        </View>}
        <Button title="대화 종료" ghost onPress={cancel}/>
      </ScrollView>
      <View style={styles.composer}>
        <TextInput style={styles.chatInput} placeholder="상대방에게 메시지 보내기" placeholderTextColor="#7188A0"
          value={message} onChangeText={setMessage} onSubmitEditing={sendChat} returnKeyType="send" maxLength={1000}/>
        <TouchableOpacity style={styles.sendButton} onPress={sendChat}><Text style={{color:C.bg,fontWeight:'900',fontSize:20}}>↑</Text></TouchableOpacity>
      </View>
    </KeyboardAvoidingView>}
    {!!toast&&<View pointerEvents="none" style={styles.toast}><Text style={{color:C.ink,lineHeight:20,fontSize:13}}>{toast}</Text></View>}
  </SafeAreaView>;
}

const styles=StyleSheet.create({
  root:{flex:1,backgroundColor:C.bg},
  topBar:{height:76,paddingHorizontal:22,flexDirection:'row',alignItems:'center',justifyContent:'space-between',borderBottomWidth:1,borderColor:C.edge},
  logo:{width:38,height:38,borderRadius:13,backgroundColor:C.mint,alignItems:'center',justifyContent:'center'},
  logoText:{color:C.bg,fontSize:24,fontWeight:'900'},brand:{color:C.ink,fontSize:17,fontWeight:'900',letterSpacing:.5},
  brandSub:{color:C.muted,fontSize:10,marginTop:2},connection:{borderWidth:1,paddingHorizontal:10,paddingVertical:8,borderRadius:30,flexDirection:'row',alignItems:'center',gap:5},
  dot:{width:7,height:7,borderRadius:10},connectionText:{fontSize:10,fontWeight:'800'},
  scrollContent:{padding:20,paddingBottom:35},
  hero:{backgroundColor:C.pane,borderRadius:24,padding:23,borderWidth:1,borderColor:'#2D5160',marginBottom:26},
  heroLabel:{color:C.mint,fontSize:10,fontWeight:'900',letterSpacing:1.9,marginBottom:12},
  heroTitle:{color:C.ink,fontSize:26,fontWeight:'900',lineHeight:38},heroDesc:{color:C.muted,lineHeight:21,fontSize:13,marginTop:11},
  heroStats:{marginTop:21,flexDirection:'row',borderTopWidth:1,borderColor:C.edge,paddingTop:15},heroStat:{color:C.mint,fontSize:11,fontWeight:'700'},
  eyebrow:{color:C.mint,fontSize:10,fontWeight:'900',letterSpacing:1.5,marginBottom:7},
  h2:{color:C.ink,fontSize:22,fontWeight:'900',letterSpacing:-.5},muted:{color:C.muted,fontSize:12},
  modeGrid:{flexDirection:'row',flexWrap:'wrap',justifyContent:'space-between',gap:11,marginBottom:24},
  modeCard:{width:'48.2%',minHeight:146,padding:15,borderRadius:19,borderWidth:1,borderColor:C.edge,backgroundColor:C.pane,position:'relative'},
  modeIcon:{width:36,height:36,borderRadius:12,alignItems:'center',justifyContent:'center',marginBottom:12},
  modeSymbol:{fontSize:27,fontWeight:'800'},modeTitle:{color:C.ink,fontSize:15,fontWeight:'900'},modeDesc:{color:C.muted,fontSize:11,marginTop:7,lineHeight:17},
  selectionDot:{position:'absolute',right:12,top:14,width:8,height:8,borderRadius:5},
  formCard:{backgroundColor:C.pane,borderWidth:1,borderColor:C.edge,borderRadius:22,padding:19,marginBottom:18},
  fieldTitle:{color:C.ink,fontSize:13,fontWeight:'800',marginBottom:9},fieldHint:{fontSize:11,color:C.muted,fontWeight:'400'},
  input:{height:49,backgroundColor:C.bg,borderColor:C.edge,borderWidth:1,borderRadius:12,paddingHorizontal:13,color:C.ink,fontSize:14},
  tags:{flexDirection:'row',flexWrap:'wrap',gap:8},pill:{borderWidth:1,borderRadius:20,paddingHorizontal:12,paddingVertical:9},pillText:{fontSize:12,fontWeight:'700'},
  confirm:{flexDirection:'row',alignItems:'center',gap:10,marginVertical:20,padding:13,backgroundColor:C.bg,borderRadius:14},
  button:{minHeight:50,alignItems:'center',justifyContent:'center',borderRadius:14,paddingHorizontal:16,marginTop:14},buttonSmall:{minHeight:38},
  primaryButton:{backgroundColor:C.mint},ghostButton:{backgroundColor:C.pane2,borderColor:C.edge,borderWidth:1},dangerButton:{backgroundColor:C.red+'21',borderColor:C.red,borderWidth:1},
  buttonText:{color:C.bg,fontWeight:'900',fontSize:14},
  footer:{color:'#7891A8',fontSize:11,textAlign:'center',lineHeight:19,marginTop:20},
  cardHeading:{color:C.ink,fontWeight:'900',fontSize:15,marginBottom:6},
  stepRow:{flexDirection:'row',gap:13,alignItems:'center',marginVertical:8},stepNumber:{width:28,height:28,borderRadius:14,backgroundColor:C.bg,alignItems:'center',justifyContent:'center'},
  searchPage:{flex:1,alignItems:'center',justifyContent:'center',padding:30},
  searchAura:{width:206,height:206,borderRadius:115,borderWidth:1,borderColor:'#316D75',justifyContent:'center',alignItems:'center',marginBottom:34,backgroundColor:'#113138'},
  searchInner:{width:142,height:142,borderRadius:90,borderColor:C.mint+'77',borderWidth:2,justifyContent:'center',alignItems:'center',backgroundColor:C.pane},
  callContent:{padding:18,paddingBottom:26},matchTop:{flexDirection:'row',justifyContent:'space-between',alignItems:'center',marginBottom:16},timer:{color:C.mint,fontSize:21,fontWeight:'900'},
  videoCard:{height:255,borderRadius:22,borderWidth:1,borderColor:C.edge,overflow:'hidden',backgroundColor:C.pane,position:'relative'},
  videoPlaceholder:{flex:1,justifyContent:'center',alignItems:'center',padding:16},remoteVideo:{width:'100%',height:'100%'},localVideo:{position:'absolute',width:91,height:112,right:10,top:10,borderRadius:13,overflow:'hidden',backgroundColor:C.bg},
  videoStatus:{position:'absolute',bottom:12,left:12,backgroundColor:'#091523D9',paddingHorizontal:10,paddingVertical:8,borderRadius:18},
  controls:{flexDirection:'row',gap:8,justifyContent:'space-between'},
  control:{flex:1,minHeight:75,borderWidth:1,borderRadius:15,borderColor:C.edge,backgroundColor:C.pane,alignItems:'center',justifyContent:'center',padding:8},
  controlIcon:{color:C.mint,fontSize:23,fontWeight:'800'},controlLabel:{fontSize:11,fontWeight:'800',marginTop:5,textAlign:'center'},
  chatCard:{backgroundColor:C.pane,borderWidth:1,borderColor:C.edge,borderRadius:17,padding:14,marginTop:18,minHeight:160},
  chatHeading:{flexDirection:'row',justifyContent:'space-between',alignItems:'center',borderBottomWidth:1,borderColor:C.edge,paddingBottom:8,marginBottom:10},
  systemBubble:{color:C.muted,fontSize:11,textAlign:'center',lineHeight:18,marginVertical:8},
  bubble:{maxWidth:'82%',borderRadius:14,paddingHorizontal:13,paddingVertical:9,marginVertical:5},
  bubbleMine:{alignSelf:'flex-end',backgroundColor:C.mint,borderBottomRightRadius:4},
  bubbleOther:{alignSelf:'flex-start',backgroundColor:C.pane2,borderBottomLeftRadius:4},
  callActions:{flexDirection:'row',justifyContent:'space-between',gap:8,marginTop:16},
  miniAction:{borderColor:C.edge,borderWidth:1,borderRadius:12,paddingVertical:12,flex:1,alignItems:'center'},miniActionText:{color:C.ink,fontSize:11,fontWeight:'800'},
  reportBox:{backgroundColor:C.pane,borderRadius:15,padding:14,marginTop:15,borderWidth:1,borderColor:C.red+'66'},
  reportItem:{paddingVertical:12,borderBottomWidth:1,borderColor:C.edge,flexDirection:'row',justifyContent:'space-between'},
  composer:{flexDirection:'row',gap:9,paddingHorizontal:14,paddingVertical:10,backgroundColor:C.bg,borderTopWidth:1,borderColor:C.edge,alignItems:'center'},
  chatInput:{flex:1,height:43,borderRadius:13,borderColor:C.edge,borderWidth:1,backgroundColor:C.pane,paddingHorizontal:14,color:C.ink,fontSize:13},
  sendButton:{width:43,height:43,borderRadius:13,backgroundColor:C.mint,alignItems:'center',justifyContent:'center'},
  toast:{position:'absolute',left:20,right:20,bottom:28,padding:14,backgroundColor:'#28405A',borderColor:C.mint+'77',borderWidth:1,borderRadius:13},
});

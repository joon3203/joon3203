"""Local Korean ASR. All MLX calls stay on one worker, including model warmup."""
import os, re, threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

MODEL='mlx-community/whisper-large-v3-turbo'
POOL=ThreadPoolExecutor(max_workers=1,thread_name_prefix='speech')
LOCK=threading.Lock()
STATUS='off'
ROOT=None
CPU=None
BACKEND=os.getenv('JUPITER_ENGINE','mlx')
DETAIL=''
INIT=threading.Lock()

def detail(stage,err):
    msg=str(err).replace(str(Path.home()),'~')
    msg=re.sub(r'https?://\S+|(?:hf_|sk-)[A-Za-z0-9_-]+','[비공개]',msg)
    return f'{stage} · {type(err).__name__} · {msg[:230]}'

def get_model():
    from huggingface_hub import snapshot_download
    import json
    files=['config.json','weights.safetensors']
    def validate(folder):
        root=Path(folder)
        config=json.loads((root/files[0]).read_text())
        if not isinstance(config,dict) or not config: raise ValueError('모델 설정 오류')
        weights=root/files[1]
        with weights.open('rb') as f:
            n=int.from_bytes(f.read(8),'little')
            if not 1<n<=16000000:raise ValueError('가중치 헤더 오류')
            header=json.loads(f.read(n))
        size=max(x['data_offsets'][1] for key,x in header.items() if key!='__metadata__')
        if weights.stat().st_size!=8+n+size:raise ValueError('가중치 다운로드 불완전')
        return str(root)
    try:
        folder=snapshot_download(repo_id=MODEL,local_files_only=True)
    except Exception:folder=None
    if folder:
        try:return validate(folder)
        except (ValueError,OSError,KeyError,TypeError,IndexError,AttributeError):pass
    return validate(snapshot_download(repo_id=MODEL,allow_patterns=files,force_download=bool(folder)))


def number(match):
    word=match[1]
    if word in ('한','두','세','네','다섯','열','스무'):
        return dict(한='1',두='2',세='3',네='4',다섯='5',열='10',스무='20')[word]
    total=digit=0
    last=10000
    for c in word:
        if c in '십백천':
            unit={'십':10,'백':100,'천':1000}[c]
            if unit>=last:return word
            total+=(digit or 1)*unit
            last=unit
            digit=0
        else:
            if digit:return word
            digit='영일이삼사오육칠팔구'.index(c)
    return str(total+digit)

def normalize(text):
    """Return a draft only. Never invoke the router."""
    raw=' '.join(text.split())
    m=re.match(r'^(?:주피터|쥬피터|주피타|주피더|jupiter)(?:야|아)?[\s,，.!?~]*',raw,re.I)
    s=(raw[m.end():] if m else raw).strip()
    x=s.rstrip('.?!~ ').replace('퍼센트','%')
    x=re.sub(r'(?<![가-힣])([일이삼사오육칠팔구십백천]+|한|두|세|네|다섯|열|스무)(?=\s*(?:분\s*(?:뒤|후|있다가)|%))',number,x)
    x=re.sub(r'^(?:반\s*시간|삼십\s*분)(?=\s*(?:뒤|후))','30분',x)
    compact=x.replace(' ','')
    cmd=s
    if compact in ('시간','지금몇시야','몇시야','몇시지','현재시간','시간알려줘'): cmd='시간'
    elif compact in ('할일목록','오늘할일','할일보여줘','할일목록보여줘'): cmd='할일 목록'
    elif compact in ('기억목록','기억보여줘','메모목록'): cmd='기억 목록'
    elif compact in ('작업폴더','작업폴더열어줘','작업폴더열어'): cmd='작업 폴더'
    elif a:=re.fullmatch(r'(?:볼륨|소리|음량)(?:을|를)?([0-9]{1,3})%?(?:(?:으)?로)?(?:해줘|맞춰줘|설정해줘|바꿔줘)?',compact):
        cmd='볼륨 '+a[1]
    elif a:=re.fullmatch(r'(?:알림\s*)?([0-9]{1,4})\s*분\s*(?:뒤에?|후에?|있다가)\s*(.*)',x):
        body=re.sub(r'\s*(?:알려\s*줘|알림(?:을)?\s*(?:설정해|해|맞춰)?\s*줘|알림)$','',a[2]).strip()
        cmd=f'알림 {a[1]}분 {body or "시간이 됐어"}'
    elif a:=re.fullmatch(r'(?:할\s*일(?:에)?(?:\s*추가)?|기억(?:해\s*줘)?)\s*[:,]?\s+(.+)',x):
        cmd=('기억 ' if x.startswith('기억') else '할일 ')+a[1]
    elif a:=re.fullmatch(r'(.+?)\s*(?:을|를)?\s*검색해\s*줘',x): cmd='검색 '+a[1]
    elif a:=re.fullmatch(r'(계산기|사파리|크롬|파인더|캘린더|유튜브|구글|깃허브|메모|터미널|코드|챗지피티)(?:을|를)?(?:실행해|켜|열어)(?:줘)?',compact):
        cmd=a[1]+' 열어'
    return dict(raw=raw,wake=bool(m),text=s,command=cmd)

def decode(pcm):
    import numpy as np
    audio=np.frombuffer(pcm,dtype='<i2').astype(np.float32)/32768.0
    if BACKEND=='cpu':
        pieces,_=CPU.transcribe(audio,language='ko',beam_size=1,condition_on_previous_text=False)
        return normalize(''.join(p.text for p in pieces))
    import mlx_whisper
    import mlx.core as mx
    result=mlx_whisper.transcribe(mx.array(audio),path_or_hf_repo=ROOT,language='ko',temperature=0.0,
                                   condition_on_previous_text=False,verbose=None)
    return normalize(result['text'])

def prepare():
    global ROOT,STATUS,DETAIL,CPU
    stage='음성 엔진 가져오기'
    try:
        if BACKEND=='cpu':
            from faster_whisper import WhisperModel
            stage='CPU 모델 불러오기'
            DETAIL=stage+' · 첫 실행 시 한국어 지원 모델 다운로드'
            try: CPU=WhisperModel('base',device='cpu',compute_type='default',local_files_only=True)
            except Exception: CPU=WhisperModel('base',device='cpu',compute_type='default')
        else:
            import mlx_whisper
            stage='모델 파일 확인 및 다운로드'
            DETAIL=stage
            ROOT=get_model()
        stage='한국어 시험 인식'
        DETAIL=stage
        decode(bytes(32000))
        DETAIL=''
        STATUS='ready'
    except Exception as err:
        DETAIL=detail(stage,err)
        print('음성 준비 실패:',DETAIL,flush=True)
        STATUS='error'

def start():
    global STATUS,DETAIL
    with INIT:
        if os.environ.get('JUPITER_VOICE')=='1' and STATUS in ('off','error'):
            STATUS='warming'
            DETAIL='엔진 시작 중'
            POOL.submit(prepare)

def recognize(pcm):
    if not 6400<=len(pcm)<=960000 or len(pcm)%2: raise ValueError('음성 길이를 확인해줘.')
    if STATUS!='ready': raise ValueError('음성 모델이 준비되지 않았어.')
    if not LOCK.acquire(False): raise ValueError('이전 음성을 처리 중이야.')
    try:
        return POOL.submit(decode,pcm).result()
    except Exception as err:
        print('음성 처리 오류:',type(err).__name__,flush=True)
        raise ValueError(detail('음성 변환',err)) from None
    finally: LOCK.release()


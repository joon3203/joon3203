"""Local Korean ASR. All MLX calls stay on one worker, including model warmup."""
import os, re, threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

MODEL='mlx-community/whisper-large-v3-turbo'
POOL=ThreadPoolExecutor(max_workers=1,thread_name_prefix='speech')
LOCK=threading.Lock()
STATUS='off'
ROOT=None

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
    import mlx_whisper
    audio=np.frombuffer(pcm,dtype='<i2').astype(np.float32)/32768.0
    result=mlx_whisper.transcribe(audio,path_or_hf_repo=ROOT,language='ko',temperature=0.0,
                                   condition_on_previous_text=False,verbose=None)
    return normalize(result['text'])

def prepare():
    global ROOT,STATUS
    try:
        from huggingface_hub import snapshot_download
        ROOT=snapshot_download(repo_id=MODEL,local_files_only=True)
        decode(bytes(32000))
        STATUS='ready'
    except Exception as err:
        print('음성 준비 실패:',type(err).__name__,str(err)[:300],flush=True)
        STATUS='error'

def start():
    global STATUS
    if os.environ.get('JUPITER_VOICE')=='1':
        STATUS='warming'
        POOL.submit(prepare)

def recognize(pcm):
    if not 6400<=len(pcm)<=960000 or len(pcm)%2: raise ValueError('음성 길이를 확인해줘.')
    if STATUS!='ready': raise ValueError('음성 모델이 준비되지 않았어.')
    if not LOCK.acquire(False): raise ValueError('이전 음성을 처리 중이야.')
    try:
        return POOL.submit(decode,pcm).result()
    except Exception as err:
        print('음성 처리 오류:',type(err).__name__,flush=True)
        raise ValueError('음성 처리 실패 · 다시 말하거나 작업실을 재시작해줘.') from None
    finally: LOCK.release()

if __name__=='__main__':
    from huggingface_hub import snapshot_download
    try: folder=snapshot_download(repo_id=MODEL,local_files_only=True)
    except Exception: folder=''
    if not folder or not all((Path(folder)/f).is_file() for f in ('config.json','weights.safetensors')):
        print('한국어 음성 인식용 Whisper 모델 다운로드 중 · 약 1.6GB',flush=True)
        snapshot_download(repo_id=MODEL,allow_patterns=['config.json','weights.safetensors'])

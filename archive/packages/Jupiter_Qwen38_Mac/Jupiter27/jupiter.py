import json,re,webbrowser,secrets
from pathlib import Path
from http.server import HTTPServer,BaseHTTPRequestHandler
key=secrets.token_hex(24)
from datetime import date,datetime
import sys,time
MODEL='mlx-community/Qwen3.8-27B-4bit'
OLD='models--mlx-community--gpt-oss-20b-MXFP4-Q8'
def retire(root,trash):
    src=root/OLD
    if src.is_symlink() or not src.is_dir():return
    if not trash.is_dir() or trash.is_symlink():raise OSError('휴지통에 접근할 수 없습니다.')
    dst=trash/(OLD+'-'+datetime.now().strftime('%Y%m%d-%H%M%S-%f'))
    if dst.exists():raise FileExistsError(dst)
    src.rename(dst)
    print('기존 GPT-OSS 모델 캐시를 휴지통으로 옮겼습니다.',dst)
def visible(raw,opened):
    if '</think>' in raw:raw=raw.split('</think>',1)[1]
    elif opened or '<think>' in raw or '<think>'.startswith(raw.strip()):return ''
    return raw.split('<|im_end|>')[0].strip()
def answer(messages,mode='medium',test=False):
    think=mode!='off'
    context=f'현재 날짜 {date.today()}. 너는 Mac에서 실행되는 JUPITER, Qwen3.8-27B 4bit 모델이다. 이 앱은 오프라인 텍스트 전용이다. 최신 정보는 확인할 수 없다. 요청이 없으면 한국어로 답하라. 질문의 목적과 제안이 실제로 양립하는지 확인하고 근거가 부족하면 한계를 밝혀라.'
    chat=[dict(role='system',content=context)]+messages
    opts=dict(tokenize=False,add_generation_prompt=True,enable_thinking=think)
    if think:opts['reasoning_effort']=mode
    prompt=tok.apply_chat_template(chat,**opts)
    n=len(tok.encode(prompt))
    if n>6144:raise ValueError('입력이 6144토큰을 넘었습니다. 새 대화에서 나눠 주세요.')
    opened=prompt.rfind('<think>')>prompt.rfind('</think>')
    limit=96 if test else 4096
    args=dict(max_tokens=limit,temperature=1.0 if think else 0.7,top_p=.95 if think else .8,top_k=20)
    if think:args.update(thinking_budget=3000)
    raw=last=''
    start=time.monotonic()
    for k,part in enumerate(stream_generate(model,processor,prompt,**args),1):
        raw+=part.text
        v=visible(raw,opened)
        if v and v!=last:
            yield dict(text=v)
            last=v
    if not last:raise ValueError('최종 답변이 없습니다. 빠른 모드로 다시 시도하세요.')
    yield dict(done=True,limit=getattr(part,'generation_tokens',k)>=limit,elapsed=round(time.monotonic()-start,1),speed=round(float(getattr(part,'generation_tps',0) or 0),1))
class Handler(BaseHTTPRequestHandler):
    def log_message(self,*a):pass
    def send(self,kind):
        self.send_response(200)
        self.send_header('Content-Type',kind+'; charset=utf-8')
        self.send_header('Cache-Control','no-store')
        self.send_header('Content-Security-Policy',"default-src 'none'; connect-src 'self'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'")
        self.end_headers()
    def do_GET(self):
        if self.path!='/' or self.headers.get('Host')!=host:return self.send_error(404)
        self.send('text/html')
        self.wfile.write(Path('index.html').read_bytes().replace(b'__TOKEN__',key.encode()))
    def do_POST(self):
        if self.path!='/chat' or self.headers.get('Host')!=host or self.headers.get('X-Jupiter')!=key or self.headers.get('Origin')!='http://'+host:return self.send_error(403)
        self.send('application/x-ndjson')
        def write(e):
            self.wfile.write((json.dumps(e,ensure_ascii=False)+'\n').encode())
        try:
            n=int(self.headers['Content-Length'])
            if not 0<n<=500000:raise ValueError('입력이 너무 깁니다.')
            data=json.loads(self.rfile.read(n))
            mode=data["mode"]
            if mode not in ("off","medium","xhigh"):raise ValueError("모드 오류")
            for event in answer(data["messages"],mode):write(event)
        except (BrokenPipeError,ConnectionResetError):pass
        except Exception as exc:write(dict(error=str(exc)[:300]))
def run():
    global host
    with HTTPServer(('127.0.0.1',0),Handler) as server:
        host='127.0.0.1:'+str(server.server_port)
        print('Jupiter  http://'+host+'  ·  종료 Ctrl+C')
        webbrowser.open('http://'+host)
        try:server.serve_forever()
        except KeyboardInterrupt:pass

if __name__=='__main__':
    from mlx_vlm import load,stream_generate
    from huggingface_hub import constants
    base=Path(sys.prefix)
    path=Path((base/'snapshot').read_text())
    if not path.is_dir():
        (base/'ready').unlink(missing_ok=True)
        sys.exit('캐시가 이동했습니다. 다시 실행하세요.')
    print('Qwen3.8 27B 불러오는 중…')
    model,processor=load(str(path))
    tok=getattr(processor,'tokenizer',processor)
    if not (base/'verified').exists():
        print('오프라인 응답 확인 중…')
        events=list(answer([dict(role='user',content='12 더하기 7은? 숫자만 써 줘.')],'off',True))
        result=events[-2]['text']
        if not re.search(r'(?<![0-9])19(?![0-9])',result):sys.exit('응답 검증 실패. 기존 모델 유지.')
        print('검증 완료.',result)
        try:retire(Path(constants.HF_HUB_CACHE),Path.home()/'.Trash')
        except OSError as exc:print('기존 모델 이동 실패. 캐시를 유지합니다.',exc)
        (base/'verified').touch()
    run()

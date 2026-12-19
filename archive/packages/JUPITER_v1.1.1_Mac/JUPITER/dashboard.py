import voice
import json, os, secrets, threading, time, webbrowser
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
from pathlib import Path
import engine as e
import jupiter as j

class Desk:
    def __init__(self):
        self.pending={}
        self.lock=threading.Lock()

    def hold(self,kind,data,**display):
        key=secrets.token_hex(16)
        with self.lock:
            self.pending={k:v for k,v in self.pending.items() if v[0]>time.monotonic()}
            if len(self.pending)>=32: raise ValueError('대기 중인 요청이 너무 많아.')
            self.pending[key]=(time.monotonic()+900,kind,data)
        return dict(token=key,kind=kind,**display)

    def plan(self,goal,history):
        p=e.propose(goal,history)
        if 'steps' not in p: return p
        return self.hold('run',(p['steps'],goal,history),**p)

    def action(self,op,s):
        if op=='state': return dict(e.snapshot(),voice=voice.STATUS,detail=voice.DETAIL,backend=voice.BACKEND)
        if op=='retry':
            voice.start()
            return dict(message='재시도')
        if op in ('approve','cancel'):
            with self.lock: item=self.pending.pop(s,None)
            if op=='cancel': return dict(message='취소했어.')
            if not item or item[0]<=time.monotonic(): raise ValueError('만료되었거나 이미 처리한 요청이야.')
            _,kind,data=item
            if kind=='send': return self.plan(*data)
            if kind=='screen': return dict(message=e.capture(data))
            steps,goal,history=data
            outputs=[]
            for step in steps:
                try: outputs.append(e.perform(step))
                except Exception as err:
                    outputs.append('중단 · '+error(err))
                    break
            message='\n\n'.join(f'{i+1}. {v}' for i,v in enumerate(outputs))
            if not goal: return dict(message=message)
            feedback=[str(v)[:3000] for v in outputs]
            return self.hold('send',(goal,history+[dict(steps=steps,results=feedback)]),
                             message=message,feedback=feedback)
        s=s.strip()
        if not s or len(s)>20000: raise ValueError('입력은 1~20,000자까지 가능해.')
        if op=='agent': return self.plan(s,[])
        if op=='chat': return dict(message=j.ask(s))
        if op=='screen': return self.hold('screen',s,message='승인 후 마우스로 영역을 선택해. 선택 즉시 이미지와 질문이 설정된 AI로 전송돼. Esc로 취소할 수 있어.')
        if op=='routine':
            name,_,body=s.partition('\n')
            steps=[x.strip() for x in body.splitlines() if x.strip()]
            e.check(steps)
            if len(name)>32: raise ValueError('이름은 32자 이내로 지정해줘.')
            with e.database() as db:
                db.execute('INSERT INTO routines VALUES (?,?)',(name,'\n'.join(steps)))
            return dict(message=name+' 루틴을 저장했어.')
        if op=='remove':
            with e.database() as db: db.execute('DELETE FROM routines WHERE name=?',(s,))
            return dict(message='루틴을 삭제했어.')
        if op=='local':
            if e.re.match(r'^(?:(?:주피터|jupiter)[,，!\s]+)?ai\s',s,e.re.I): raise ValueError('AI 질문 탭에서 전송해줘.')
            if '\n' in s and not s.startswith('작성 '):
                steps=[x.strip() for x in s.splitlines() if x.strip()]
                e.check(steps)
                return self.hold('run',(steps,None,[]),steps=steps,message='순서대로 실행할게. 실패하면 남은 단계는 중단돼.')
            return dict(message=j.command(s))
        raise ValueError('알 수 없는 요청')

def error(err):
    if isinstance(err,FileExistsError): return '이미 있는 파일이야. 다른 이름을 사용해줘.'
    if isinstance(err,e.sqlite3.IntegrityError): return '같은 이름의 루틴이 있어.'
    if isinstance(err,json.JSONDecodeError): return 'JSON 형식을 해석하지 못했어.'
    if isinstance(err,e.subprocess.TimeoutExpired): return '응답 시간이 초과됐어.'
    if isinstance(err,e.subprocess.CalledProcessError): return 'Mac 명령 실패 · 앱 설치와 접근 권한을 확인해줘.'
    return str(err)[:500] or type(err).__name__

class Handler(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def reply(self,body,mime='application/json'):
        self.send_response(200)
        self.send_header('Content-Type',mime+'; charset=utf-8')
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Content-Type-Options','nosniff')
        self.send_header('Content-Security-Policy',"default-src 'none'; connect-src 'self'; script-src 'self' 'unsafe-inline'; worker-src 'self'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'")
        self.send_header('Content-Length',str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def do_GET(self):
        if self.path not in ('/','/voice.js','/pcm.js') or self.headers.get('Host')!=self.server.host: return self.send_error(404)
        if self.path!='/': return self.reply(Path(__file__).with_name(self.path[1:]).read_bytes(),'application/javascript')
        self.reply(Path(__file__).with_name('index.html').read_bytes(),'text/html')
    def do_POST(self):
        if (self.path not in ('/api','/speech') or self.headers.get('Host')!=self.server.host or
            self.headers.get('Origin')!='http://'+self.server.host or
            not secrets.compare_digest(self.headers.get('X-Jupiter',''),self.server.key)):
            return self.send_error(403)
        try:
            n=int(self.headers.get('Content-Length',0))
            if self.path=='/speech':
                if self.headers.get('Content-Type')!='application/octet-stream' or not 6400<=n<=960000 or n%2:
                    raise ValueError('16kHz PCM 입력만 지원해.')
                audio=self.rfile.read(n)
                if len(audio)!=n: raise ValueError('음성 전송이 끊겼어.')
                result=voice.recognize(audio)
                return self.reply(json.dumps(result).encode())
            if not 0<n<=128000: raise ValueError('요청 크기 오류')
            data=json.loads(self.rfile.read(n))
            result=self.server.desk.action(data['op'],data['s'])
        except Exception as err: result=dict(error=error(err))
        self.reply(json.dumps(result).encode())

def server():
    srv=ThreadingHTTPServer(('127.0.0.1',0),Handler)
    srv.host='127.0.0.1:'+str(srv.server_port)
    srv.key=secrets.token_urlsafe(32)
    srv.desk=Desk()
    return srv

def ticks():
    while True:
        try: e.fire()
        except Exception as err: print(error(err))
        time.sleep(5)

if __name__=='__main__':
    os.umask(0o077)
    voice.start()
    with server() as srv:
        url='http://'+srv.host+'/#'+srv.key
        print('JUPITER 1.1.1 · 종료 Ctrl+C\n개인 접속 주소 (공유 금지)',url,flush=True)
        threading.Thread(target=ticks,daemon=True).start()
        if not os.getenv('JUPITER_HEADLESS'): webbrowser.open(url)
        try: srv.serve_forever()
        except KeyboardInterrupt: pass

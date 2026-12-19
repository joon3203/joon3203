import json,re,webbrowser,secrets
from pathlib import Path
from http.server import HTTPServer,BaseHTTPRequestHandler
key=secrets.token_hex(24)
def visible(raw):
    marker='<|channel|>final<|message|>'
    if marker not in raw: return ''
    return raw.split(marker,1)[1].split('<|',1)[0].rstrip('<')
def answer(messages):
    prompt=tok.apply_chat_template([dict(role='system',content='한국어로 간결하고 정확히 답하세요. 사용자가 요청할 때만 다른 언어를 쓰세요.')]+messages,tokenize=True,add_generation_prompt=True)
    if len(prompt)>16384:
        raise ValueError('대화가 너무 깁니다. 새 대화를 열어 주세요.')
    raw=last=''
    for part in stream_generate(model,tok,prompt=prompt,max_tokens=4096):
        raw+=part.text
        v=visible(raw)
        if v!=last:
            yield dict(text=v)
            last=v
    if not last.strip():raise ValueError('최종 답변이 나오지 않았습니다. 질문을 짧게 나눠 주세요.')
    yield dict(done=True,limit=getattr(part,'finish_reason',None)=='length')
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
            for event in answer(data):write(event)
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
    from mlx_lm import load,stream_generate
    print('기존 GPT-OSS 모델을 불러오는 중…')
    model,tok=load('mlx-community/gpt-oss-20b-MXFP4-Q8')
    run()

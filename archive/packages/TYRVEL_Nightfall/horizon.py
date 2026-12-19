"""TYRVEL Nightfall. Single-user, loopback-only launcher. Python 3.9+."""
import getpass,json,os,pathlib,threading,webbrowser,urllib.request,urllib.error
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer

ROOT=pathlib.Path(__file__).resolve().parent
MODEL=os.environ.get('TYRVEL_MODEL','gpt-6.3-astra')
KEY=os.environ.get('OPENAI_API_KEY','').strip()
def ask(history):
    payload=json.dumps(dict(model=MODEL,input=history,store=False,max_output_tokens=3000)).encode()
    req=urllib.request.Request('https://api.openai.com/v1/responses',data=payload,headers={'Content-Type':'application/json','Authorization':'Bearer '+KEY})
    with urllib.request.urlopen(req,timeout=160) as r:
        data=json.load(r)
    answer='\n'.join(p.get('text') or p.get('refusal','') for item in data.get('output',[]) if item.get('type')=='message' for p in item.get('content',[]) if p.get('type') in ('output_text','refusal'))
    if data.get('status')=='incomplete' and answer:
        answer+='\n[응답이 길이 제한 등으로 중단됐어.]'
    return answer

class Page(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def reply(self,code,x):
        html=isinstance(x,bytes)
        data=x if html else json.dumps(x,ensure_ascii=False).encode('utf-8')
        self.send_response(code)
        self.send_header('Content-Type',('text/html' if html else 'application/json')+'; charset=utf-8')
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Frame-Options','DENY')
        self.send_header('X-Content-Type-Options','nosniff')
        self.send_header('Content-Length',str(len(data)))
        self.end_headers()
        self.wfile.write(data)
    def do_GET(self):
        if self.headers.get('Host')!=self.server.address:return self.reply(403,{})
        if self.path=='/':return self.reply(200,(ROOT/'TYRVEL_Nightfall.html').read_bytes())
        if self.path=='/status':return self.reply(200,dict(ready=bool(KEY),model=MODEL))
        self.reply(404,{})
    def do_POST(self):
        host=self.server.address
        if self.path!='/ask' or self.headers.get('Host')!=host or self.headers.get('Origin')!='http://'+host or self.headers.get('X-Tyrvel')!='1' or self.headers.get_content_type()!='application/json':
            return self.reply(403,dict(error='로컬 작업 공간에서만 요청할 수 있어.'))
        if not KEY:return self.reply(400,dict(error='API 키가 없어.'))
        try:
            size=int(self.headers.get('Content-Length','0'))
            if not 0<size<=650000:raise ValueError
            h=json.loads(self.rfile.read(size))['input']
            if not isinstance(h,list) or not 1<=len(h)<=11:raise ValueError
            history=[]
            for item in h:
                if item['role'] not in ('user','assistant') or not isinstance(item['content'],str) or len(item['content'])>40000:raise ValueError
                history.append(dict(role=item['role'],content=item['content']))
        except (ValueError,KeyError,TypeError):
            return self.reply(400,dict(error='입력 형식 또는 크기를 확인해 줘.'))
        try:answer=ask(history)
        except urllib.error.HTTPError as e:
            msg={401:'API 키를 확인해 줘.',403:'모델 접근 권한을 확인해 줘.',404:'사용 가능한 모델 이름을 확인해 줘.',429:'API 사용 한도나 잔액을 확인해 줘.'}.get(e.code,'API 오류 '+str(e.code))
            return self.reply(502,dict(error=msg))
        except Exception:
            return self.reply(502,dict(error='API 연결에 실패했어. 인터넷, 인증서, 응답 시간을 확인해 줘.'))
        self.reply(200,dict(answer=answer,error='텍스트 응답이 없어. 모델과 한도를 확인해 줘.'))

def server(port):
    s=ThreadingHTTPServer(('127.0.0.1',port),Page)
    s.address='127.0.0.1:'+str(s.server_port)
    return s

if __name__=='__main__':
    if not KEY:
        print('OpenAI API는 별도 과금됩니다. 키를 입력하지 않고 Enter를 누르면 웹 모드로 열립니다.')
        KEY=getpass.getpass('OpenAI API key (화면에 표시되지 않음) > ').strip()
    with server(48751) as s:
        url='http://'+s.address
        print(url,'  |  종료 Ctrl+C  | ',MODEL if KEY else 'Web')
        threading.Timer(.5,lambda:webbrowser.open(url)).start()
        try:s.serve_forever()
        except KeyboardInterrupt:pass

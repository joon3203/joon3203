from live import Online,decision
from monitor import read_positions,mark,gate,numeric,shutil
from broker import accounts,token,ranking,astra,SYMBOL
from core import Feed,Paper,stats,quote
from datetime import datetime,timezone
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
from pathlib import Path
import threading,time,webbrowser,secrets,json,math,sys,getpass,os

class Lab:
    def __init__(self,demo=False,limit=0):
        self.demo=demo
        self.limit=limit
        self.used=0
        self.model=Online()
        self.scan='대기'
        self.ws='대기'
        self.news='꺼짐' if not limit else '후보 대기'
        self.watch=[]
        self.feeds={}
        self.ai={}
        self.paper=Paper()
        self.control=Paper()
        self.state={}
        self.seen=set()
        self.port=dict(at=0,status='꺼짐',items=[])
    def portfolio(self,key,account):
        while True:
            try: self.port=read_positions(key,account)
            except Exception as e:
                code=getattr(e,'code',type(e).__name__)
                self.port=dict(at=time.time(),status='조회 실패 '+str(code),items=[])
                if code in (401,403): return
            time.sleep(15)
    def snapshot(self): return self.state
    def ranks(self,key,backup):
        while True:
            try:
                self.watch=ranking(key)
                self.scan='미국 1일 상승률 상위 · '+time.strftime('%H:%M:%S')
            except Exception as e:
                self.scan='순위 실패 '+str(getattr(e,'code',type(e).__name__))+' · '+('수동 목록' if backup else '60초 후 재시도')
                self.watch=backup
            time.sleep(60)
    def desired(self):
        return list(dict.fromkeys(self.watch+[h['symbol'] for h in self.port['items'][:25]]+[p['symbol'] for p in (self.paper.pos,self.control.pos) if p]))
    def socket(self,key):
        from websockets.sync.client import connect
        backoff=2
        while True:
            if not self.desired():
                time.sleep(1)
                continue
            try:
                with connect('wss://openapi-ws.tossinvest.com/ws/v1',additional_headers={'Authorization':'Bearer '+key},
                             proxy=None,open_timeout=10,close_timeout=2,ping_interval=20,ping_timeout=10) as ws:
                    codes=[]
                    start=ping=time.monotonic()
                    while True:
                        new=self.desired()
                        if not new: break
                        if set(new)!=set(codes):
                            ws.send(json.dumps([dict(type=t,codes=new) for t in ('trade:us','orderbook:us')]))
                            deadline=time.monotonic()+10
                            while True:
                                msg=json.loads(ws.recv(timeout=max(.01,deadline-time.monotonic())))
                                if msg.get('type')=='subscriptions': break
                                if msg.get('type')=='error' or time.monotonic()>deadline: raise ConnectionError()
                            accepted=[s for s in new if all(t+':'+s in msg['subscribed'] for t in ['trade:us','orderbook:us'])]
                            if not accepted: raise PermissionError()
                            self.feeds={s:self.feeds.get(s) or Feed(s) for s in accepted}
                            self.ws=f'구독 {len(accepted)}/{len(new)}'
                            codes=new
                        if time.monotonic()-ping>=60:
                            ws.send('PING')
                            ping=time.monotonic()
                        if time.monotonic()-start>60: backoff=2
                        try: m=json.loads(ws.recv(timeout=1))
                        except TimeoutError: continue
                        if m.get('type')=='error': raise ConnectionError()
                        sym=m.get('topic','').split(':')[-1]
                        if sym in self.feeds: self.feeds[sym].frame(m)
                self.feeds={}
                self.ws='목록 대기'
            except Exception as e:
                self.feeds={}
                code=getattr(getattr(e,'response',None),'status_code',None)
                self.ws='연결 실패 '+str(code or type(e).__name__)
                if code in (401,403):
                    self.ws+=' · 인증 확인 후 재실행'
                    return
                time.sleep(backoff)
                backoff=min(60,2*backoff)
    def research(self,key):
        while self.used<self.limit:
            candidates=[q for q in self.state.get('quotes',[]) if q['symbol'] in self.watch and q['symbol'] not in self.seen and q.get('move') is not None and q['move']>0 and q['spread']<=.25]
            if not candidates:
                time.sleep(1)
                continue
            s=max(candidates,key=lambda q:q['move'])['symbol']
            self.seen.add(s)
            self.used+=1
            self.news=s+' 검토 중'
            try:
                self.ai[s]=astra(s,key)
                self.news=s+' 완료'
            except Exception as e:
                self.news=s+' 실패 '+str(getattr(e,'code',type(e).__name__))
                if getattr(e,'code',0) in (401,403,404,429): return
            time.sleep(10)
    def synthetic(self):
        self.watch=['DEMO','SAMPLE','TEST']
        self.feeds={s:Feed(s,True) for s in self.watch}
        self.ws='합성 시세'
        self.scan='데모 전용'
        start=time.time()
        while True:
            t=time.time()-start
            self.port=dict(at=time.time(),status='가상 보유',items=[dict(symbol='DEMO',qty=2,avg=10,price=10)])
            for i,(s,f) in enumerate(self.feeds.items()):
                p=round((10+i*5)*(1+.018*math.sin(t/13+i)),3)
                stamp=datetime.now(timezone.utc).isoformat()
                for topic,data in zip(f.topics,[dict(price=p,volume=20),dict(asks=[dict(price=p+.01,volume=100)],bids=[dict(price=p,volume=180)])]):
                    f.frame(dict(type='message',topic=topic+':'+s,data=dict(timestamp=stamp,**data)))
            time.sleep(.2)
    def run(self):
        out=Path.home()/'ICARUS-21-logs'
        out.mkdir(exist_ok=True,mode=0o700)
        path=out/(('demo-' if self.demo else 'paper-')+time.strftime('%Y%m%d-%H%M%S')+'.jsonl')
        print('기록',path,flush=True)
        with path.open('a',encoding='utf8') as log:
            while True:
                t=time.time()
                quotes=[q for f in self.feeds.values() if (q:=quote(f.snapshot(),t))]
                portfolio=mark(self.port,self.feeds,t)
                alerts=[]
                for h in portfolio['items']:
                    q=next((q for q in quotes if q['symbol']==h['symbol']),None)
                    if not h['live']: alerts.append(h['symbol']+' 최근 체결 없음')
                    if not q: alerts.append(h['symbol']+' 호가 공백')
                    elif q['spread']>=.5: alerts.append(h['symbol']+' 호가 차이 0.5% 이상')
                quotes=[q for q in quotes if q['symbol'] in self.watch or any(p and p['symbol']==q['symbol'] for p in (self.paper.pos,self.control.pos))]
                self.model.observe(t,quotes)
                if self.control is not None:
                    start_control=self.control.pos
                    result=self.control.step(t,[dict(q) for q in quotes])
                    if result or (not start_control and self.control.pos):
                        log.write(json.dumps(dict(result or self.control.pos,group='control'),ensure_ascii=False)+'\n')
                        log.flush()
                old=self.paper.pos
                row=self.paper.step(t,quotes,self.ai if self.limit else None,online=True)
                if row or (not old and self.paper.pos):
                    log.write(json.dumps(dict(row or self.paper.pos,group='primary'),ensure_ascii=False)+'\n')
                    log.flush()
                self.state=dict(learning=self.model.info(),signal=decision(t,self.paper.pos,self.paper.rows,quotes),at=t,port=portfolio,alerts=alerts,ocr=bool(shutil.which('tesseract')),
                    gate=gate(self.paper.rows,self.demo,True),demo=self.demo,scan=self.scan,ws=self.ws,watch=self.watch,quotes=quotes,
                    ai=list(self.ai.values()),news=self.news,limit=self.limit,used=self.used,pos=self.paper.pos,
                    control=stats(self.control.rows),stats=stats(self.paper.rows),rows=self.paper.rows[-100:][::-1])
                time.sleep(.25)

def serve(feed):
    route='/'+secrets.token_hex(16)+'/'
    html=Path(__file__).with_name('index.html').read_bytes()
    class Handler(BaseHTTPRequestHandler):
        def log_message(self,*a): pass
        def do_POST(self):
            host='127.0.0.1:8756'
            if (self.path!=route+'ocr' or self.headers.get('Host')!=host or
                self.headers.get('Origin')!='http://'+host or self.headers.get('Content-Type')!='image/png'):
                return self.send_error(403)
            size=self.headers.get('Content-Length','')
            if not size.isdigit() or not 0<int(size)<1000000: return self.send_error(413)
            result=json.dumps({'price':numeric(self.rfile.read(int(size)))}).encode()
            self.send_response(200)
            self.send_header('Content-Type','application/json')
            self.send_header('Cache-Control','no-store')
            self.end_headers()
            self.wfile.write(result)
        def do_GET(self):
            if self.headers.get('Host')!='127.0.0.1:8756': return self.send_error(403)
            if self.path==route: body,mime=html,'text/html'
            elif self.path==route+'state': body,mime=json.dumps(feed.snapshot()).encode(),'application/json'
            else: return self.send_error(404)
            self.send_response(200)
            self.send_header('Content-Type',mime+'; charset=utf-8')
            self.send_header('Cache-Control','no-store')
            self.send_header('Content-Security-Policy',"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'")
            self.end_headers()
            self.wfile.write(body)
    with ThreadingHTTPServer(('127.0.0.1',8756),Handler) as server:
        url='http://127.0.0.1:8756'+route
        print(url,'· 종료 Ctrl+C',flush=True)
        webbrowser.open(url)
        server.serve_forever()

def spawn(fn,*args):
    threading.Thread(target=fn,args=args,daemon=True).start()

if __name__=='__main__':
    if sys.argv[1:] in (['--paper'],['--quick']):
        quick=sys.argv[1]=='--quick'
        try:
            import websockets.sync.client
            backup=[] if quick else input('순위 오류 시 예비 티커 (예 AAPL,MSFT 또는 Enter): ').upper().split(',')
            backup=list(dict.fromkeys(s.strip() for s in backup if SYMBOL.fullmatch(s.strip())))[:20]
            limit=0 if quick else int(input('Astra 웹 검색 유료 호출 상한 0~10 (세션당, 기본 0): ') or '0')
            if not 0<=limit<=10: sys.exit('상한 오류')
            ai=getpass.getpass('OpenAI API key: ').strip() if limit else ''
            if limit and not ai: sys.exit('키 없음')
            key=token()
            if not key: sys.exit('인증값 없음')
            account=''
            if not quick and input('미국 보유 종목을 이 맥에 표시할까요? (y / 기본 꺼짐): ').lower()=='y':
                ids=accounts(key)
                print('accountSeq',ids)
                account=input('조회할 accountSeq: ').strip()
                if account not in ids: sys.exit('계좌 불일치')
        except Exception as e: sys.exit('준비 실패 · '+str(getattr(e,'code',type(e).__name__)))
        lab=Lab(False,limit)
        if account: spawn(lab.portfolio,key,account)
        spawn(lab.ranks,key,backup)
        spawn(lab.socket,key)
        if limit: spawn(lab.research,ai)
    else:
        lab=Lab(True)
        spawn(lab.synthetic)
    spawn(lab.run)
    try: serve(lab)
    except KeyboardInterrupt: pass
    except OSError: sys.exit('8756 포트 점유 중 · 이전 창의 터미널에서 Ctrl+C')

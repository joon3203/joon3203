import argparse, getpass, json, math, re, secrets, sys, threading, time, webbrowser
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib import request, parse, error

class NoRedirect(request.HTTPRedirectHandler):
    def redirect_request(self,*args):
        return None

def token():
    print('토스 WTS 설정 → Open API · 입력은 숨김 처리됩니다. 새 토큰 발급 시 기존 토큰이 무효화됩니다.')
    ident=getpass.getpass('Client ID (기존 토큰 사용 시 Enter): ').strip()
    if not ident:
        return getpass.getpass('Access token: ').strip()
    secret=getpass.getpass('Client secret: ').strip()
    if not secret: return ''
    payload=parse.urlencode(dict(grant_type='client_credentials',client_id=ident,client_secret=secret)).encode()
    req=request.Request('https://openapi.tossinvest.com/oauth2/token',data=payload,headers={'Content-Type':'application/x-www-form-urlencoded'})
    with request.build_opener(NoRedirect).open(req,timeout=12) as f:
        return json.load(f)['access_token']

def number(x):
    n=float(x)
    if not math.isfinite(n) or n<=0: raise ValueError()
    return n

class Feed:
    def __init__(self,symbol,demo=False):
        self.symbol=symbol
        self.topics=['trade:us','orderbook:us']
        self.lock=threading.Lock()
        self.data=dict(symbol=symbol,demo=demo,epoch=0)
        self.reset('연결 준비')
    def reset(self,status):
        with self.lock:
            self.data.update(status=status,book=None,tick=None,epoch=self.data['epoch']+1)
    def snapshot(self):
        with self.lock: return dict(self.data)
    def frame(self,m):
        kind=m.get('type')
        if kind=='subscriptions':
            if not all(t+':'+self.symbol in m.get('subscribed',[]) for t in self.topics):
                raise PermissionError()
            self.reset('구독 확인 · 갱신 대기')
        elif kind=='error':
            if m.get('error',{}).get('code')=='server-shutdown': raise ConnectionError()
            raise PermissionError()
        elif kind=='message':
            topic=m.get('topic')
            if topic not in [t+':'+self.symbol for t in self.topics]: return
            k='book' if topic.startswith('orderbook:') else 'tick'
            v=None
            try:
                d=m['data']
                if d.get('currency','USD')!='USD': raise ValueError()
                stamp=datetime.fromisoformat(d['timestamp'].replace('Z','+00:00'))
                if stamp.tzinfo is None: raise ValueError()
                ts=stamp.timestamp()
                if k=='book':
                    b,a=d['bids'][0],d['asks'][0]
                    bid,ask=number(b['price']),number(a['price'])
                    if ask<bid: raise ValueError()
                    v=dict(ts=ts,bid=bid,ask=ask,bv=number(b['volume']),av=number(a['volume']))
                else: v=dict(ts=ts,price=number(d['price']),volume=number(d['volume']))
            except (LookupError,TypeError,ValueError,AttributeError): pass
            with self.lock:
                old=self.data[k]
                if v and old and v['ts']<old['ts']: return
                self.data.update(status='수신 중',**{k:v})
    def run(self,key):
        from websockets.sync.client import connect
        delay=2
        while True:
            try:
                with connect('wss://openapi-ws.tossinvest.com/ws/v1',additional_headers={'Authorization':'Bearer '+key},proxy=None,open_timeout=10,close_timeout=2,ping_interval=20,ping_timeout=10) as ws:
                    ws.send(json.dumps([dict(type=t,codes=[self.symbol]) for t in self.topics]))
                    ack=json.loads(ws.recv(timeout=10))
                    if ack.get('type')!='subscriptions': raise ConnectionError()
                    self.frame(ack)
                    start=last=time.monotonic()
                    while True:
                        if time.monotonic()-last>=60:
                            ws.send('PING')
                            last=time.monotonic()
                        if time.monotonic()-start>60: delay=2
                        try: raw=ws.recv(timeout=2)
                        except TimeoutError: continue
                        self.frame(json.loads(raw))
            except PermissionError:
                self.reset('구독 거절 · 티커와 권한 확인 후 재시작')
                return
            except Exception as e:
                code=getattr(getattr(e,'response',None),'status_code',0)
                if code in (401,403):
                    self.reset('인증 실패 · 토큰과 허용 IP 확인 후 재시작')
                    return
                self.reset(f'연결 중단 · {type(e).__name__} · {delay}초 후 재접속')
                time.sleep(delay)
                delay=min(delay*2,60)
    def simulate(self):
        while True:
            p=round(100+math.sin(time.time()/7)*.3,2)
            stamp=datetime.now(timezone.utc).isoformat()
            for t,d in zip(self.topics,[dict(price=p,volume=8),dict(bids=[dict(price=p,volume=140)],asks=[dict(price=round(p+.02,2),volume=200)])]):
                self.frame(dict(type='message',topic=t+':'+self.symbol,data=dict(timestamp=stamp,**d)))
            time.sleep(.3)

def serve(feed):
    route='/'+secrets.token_hex(16)+'/'
    html=Path(__file__).with_name('index.html').read_bytes()
    class Handler(BaseHTTPRequestHandler):
        def log_message(self,*a): pass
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

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--demo',action='store_true')
    parser.add_argument('symbol',nargs='?')
    args=parser.parse_args()
    symbol='DEMO' if args.demo else (args.symbol or input('미국 티커 (예 AAPL): ')).strip().upper()
    if not re.fullmatch('[A-Z][A-Z0-9.-]{0,14}',symbol): sys.exit('티커를 확인하세요.')
    feed=Feed(symbol,args.demo)
    if args.demo: worker=threading.Thread(target=feed.simulate,daemon=True)
    else:
        try:
            import websockets.sync.client
            key=token()
            if not key or not key.isascii() or not key.isprintable(): sys.exit('인증값 확인 필요')
        except error.HTTPError as e: sys.exit(f'인증 HTTP {e.code} · 키, 허용 IP 확인')
        except Exception as e: sys.exit('연결 준비 실패 · '+type(e).__name__+' · start.command로 재실행')
        worker=threading.Thread(target=feed.run,args=(key,),daemon=True)
    worker.start()
    try: serve(feed)
    except KeyboardInterrupt: pass
    except OSError: sys.exit('8756 포트가 사용 중입니다. 이전 실행을 종료하세요.')

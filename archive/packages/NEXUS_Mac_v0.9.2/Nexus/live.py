"""Optional loopback-only Python backend for the NEXUS browser window picker."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import json, secrets, webbrowser, argparse, threading
import cv2
import numpy as np
from vision import Tracker, detect

class Interface(BaseHTTPRequestHandler):
    timeout=5

    def handle(self):
        try:
            super().handle()
        except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
            # Stopping capture aborts an in-flight POST in the browser.
            pass

    def log_message(self,*args):
        pass

    def send(self,code,body=b'',mime='text/plain'):
        self.send_response(code)
        self.send_header('Content-Type',mime)
        self.send_header('Content-Length',str(len(body)))
        self.send_header('Cache-Control','no-store')
        self.send_header('Referrer-Policy','no-referrer')
        self.send_header('X-Frame-Options','DENY')
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        s=self.server
        if self.headers.get('Host')!=s.host or self.path!=s.entry:
            return self.send(404)
        self.send(200,s.page,'text/html; charset=utf-8')

    def do_POST(self):
        s=self.server
        if (self.headers.get('Host')!=s.host or self.headers.get('Origin')!=s.origin
            or self.path!=s.entry+'frame' or self.headers.get_content_type()!='image/jpeg'):
            return self.send(403)
        try:
            n=int(self.headers['Content-Length'])
            key=int(self.headers['X-Nexus-Session'])
            if not 0<n<=4_000_000: return self.send(413)
            buf=self.rfile.read(n)
            img=cv2.imdecode(np.frombuffer(buf,np.uint8),cv2.IMREAD_COLOR)
            if img is None or img.shape[0]>900 or img.shape[1]>1280: return self.send(400)
            ident=(key,img.shape)
            dets=detect(img)[:120]
            with s.lock:
                if s.previous!=ident:
                    s.previous=ident
                    s.tracker=Tracker()
                bars=s.tracker.update(dets,img.shape[1]*.052)
            self.send(200,json.dumps(bars).encode(),'application/json')
        except (ValueError,TypeError,cv2.error):
            self.send(400)

def serve():
    cv2.setNumThreads(1)
    s=ThreadingHTTPServer(('127.0.0.1',0),Interface)
    s.host='127.0.0.1:'+str(s.server_port)
    s.origin='http://'+s.host
    s.entry='/'+secrets.token_urlsafe(24)+'/'
    s.lock=threading.Lock()
    s.previous=None
    template=Path(__file__).with_name('NEXUS_Live.html').read_text(encoding='utf-8')
    s.page=template.replace('const backend=null;', "const backend='frame';").encode()
    return s

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--no-browser',action='store_true')
    args=p.parse_args()
    with serve() as s:
        url=s.origin+s.entry
        print('NEXUS · 이 주소를 Chrome에서 열어 주세요. 종료는 Ctrl+C입니다.',flush=True)
        print(url,flush=True)
        if not args.no_browser:
            threading.Timer(.4,webbrowser.open,args=(url,)).start()
        try: s.serve_forever()
        except KeyboardInterrupt: pass

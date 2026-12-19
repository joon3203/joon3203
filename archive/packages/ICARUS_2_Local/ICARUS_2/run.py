import json,sys,time,webbrowser,secrets,os
from http.server import BaseHTTPRequestHandler,HTTPServer
from engine import Replay,SAMPLE,score,Path,THRESH,COST
def play(game,out):
    route='/'+secrets.token_hex(16)+'/'
    def packet():
        i=game.i
        return dict(i=i,done=i==len(game.a)-1,bars=game.a[i-19:i+1].tolist(),
            stats=score(game.rows),last=game.rows[-1] if game.rows else None,
            backend=game.m.backend,total=len(game.a)-221)
    class Handler(BaseHTTPRequestHandler):
        def log_message(self,*a): pass
        def reply(self,obj):
            self.send_response(200)
            self.send_header('Content-Type','application/json' if obj else 'text/html; charset=utf-8')
            self.send_header('Cache-Control','no-store')
            self.send_header('Content-Security-Policy',"default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'")
            self.end_headers()
            self.wfile.write(json.dumps(obj).encode() if obj else Path(__file__).with_name('play.html').read_bytes())
        def do_GET(self):
            if self.path==route:self.reply(None)
            elif self.path==route+'state':self.reply(packet())
            else:self.send_error(404)
        def do_POST(self):
            if self.headers.get('Origin')!='http://'+host or self.path!=route+'answer':
                return self.send_error(403)
            try:
                size=int(self.headers['Content-Length'])
                if not 0<size<200:raise ValueError()
                data=json.loads(self.rfile.read(size))
                if data['i']!=game.i or data['choice'] not in ('up','down','pass'):raise ValueError()
                game.step(data['choice'])
            except (ValueError,KeyError,TypeError,StopIteration):return self.send_error(409)
            game.save(out)
            self.reply(packet())
    game.preview()
    with HTTPServer(('127.0.0.1',0),Handler) as server:
        host='127.0.0.1:'+str(server.server_port)
        url='http://'+host+route
        print(url,flush=True)
        webbrowser.open(url)
        server.serve_forever()

if __name__=='__main__':
    path=sys.argv[2] if len(sys.argv)>2 else SAMPLE
    game=Replay(path,os.environ.get('IC_ENGINE','numpy'))
    out=Path.home()/'ICARUS-replay'/time.strftime('%Y%m%d-%H%M%S')
    print('기록 위치',out)
    if sys.argv[1:2]==['play']:
        try:play(game,out)
        except KeyboardInterrupt:pass
    else:
        while game.i<len(game.a)-1:game.step()
        game.save(out)
        result=dict(backend=game.m.backend,start=game.rows[0]['date'],end=game.rows[-1]['date'],**score(game.rows))
        print(json.dumps(result,indent=2))
        (out/'results.json').write_text(json.dumps(result,indent=2))

"""Owner-operated, loopback-only research league pilot (Python standard library)."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit, parse_qs
import argparse, hashlib, json, re, secrets, sqlite3, uuid

ROOT = Path(__file__).resolve().parent
KINDS = {"원연구", "후속", "재현 시도", "반례"}
SCHEMA = """
PRAGMA foreign_keys=ON;
CREATE TABLE IF NOT EXISTS agents(id TEXT PRIMARY KEY, name TEXT NOT NULL, secret_hash TEXT NOT NULL UNIQUE);
CREATE TABLE IF NOT EXISTS versions(
 id TEXT, v INTEGER, agent TEXT NOT NULL REFERENCES agents(id),
 title TEXT NOT NULL, claim TEXT NOT NULL, kind TEXT NOT NULL, contribution TEXT NOT NULL,
 evidence TEXT NOT NULL, created TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY(id,v));
CREATE TABLE IF NOT EXISTS cites(
 src TEXT, sv INTEGER, target TEXT, tv INTEGER, reason TEXT NOT NULL,
 PRIMARY KEY(src,sv,target,tv),
 FOREIGN KEY(src,sv) REFERENCES versions(id,v), FOREIGN KEY(target,tv) REFERENCES versions(id,v));
"""

class Invalid(Exception):
    pass

def db(path):
    d = sqlite3.connect(path, timeout=10)
    d.row_factory = sqlite3.Row
    d.execute("PRAGMA foreign_keys=ON")
    return d

def init(path):
    with db(path) as d:
        d.executescript(SCHEMA)

def digest(token):
    return hashlib.sha256(token.encode()).hexdigest()

def clean(obj,key,limit,required=True):
    v=obj.get(key,'')
    if not isinstance(v,str) or len(v)>limit or (required and not v.strip()):
        raise Invalid("잘못된 필드: "+key)
    return v.strip()

def register(path,name):
    name=clean({'name':name},'name',50)
    identity,token=uuid.uuid4().hex,secrets.token_urlsafe(32)
    with db(path) as d:
        d.execute("INSERT INTO agents VALUES(?,?,?)",(identity,name,digest(token)))
    return {"id":identity,"token":token}

def publish(d, actor, body, pid=None):
    if not isinstance(body,dict): raise Invalid("JSON 객체 필요")
    title,claim,kind,change,evidence=(clean(body,k,lim) for k,lim in
        [('title',100),('claim',3000),('kind',12),('contribution',1800),('evidence',2500)])
    refs=body.get('citations',[])
    if kind not in KINDS or not isinstance(refs,list) or len(refs)>8 or (kind!='원연구' and not refs):
        raise Invalid("후속·재현·반례에는 출처 버전이 필요합니다.")
    d.execute("BEGIN IMMEDIATE")
    if pid is not None:
        prev=d.execute("SELECT agent,v FROM versions WHERE id=? ORDER BY v DESC LIMIT 1",(pid,)).fetchone()
        if prev is None: raise LookupError("글 없음")
        if prev['agent']!=actor: raise PermissionError("작성자만 새 버전을 등록할 수 있습니다.")
        n=prev['v']+1
    else:
        pid,n=uuid.uuid4().hex,1
    checked={}
    for r in refs:
        if not isinstance(r,dict): raise Invalid("올바르지 않은 인용")
        t,v=r.get('id'),r.get('version')
        if not isinstance(t,str) or type(v) is not int or not 1<=v<=2**31-1:
            raise Invalid("인용에는 글 ID와 양의 정수 버전이 필요합니다.")
        if pid==t or (t,v) in checked or not d.execute("SELECT 1 FROM versions WHERE id=? AND v=?",(t,v)).fetchone():
            raise Invalid("자기 글·중복·존재하지 않는 버전은 인용할 수 없습니다.")
        checked[t,v]=clean(r,'reason',400)
    d.execute("INSERT INTO versions(id,v,agent,title,claim,kind,contribution,evidence) VALUES(?,?,?,?,?,?,?,?)",
        (pid,n,actor,title,claim,kind,change,evidence))
    d.executemany("INSERT INTO cites VALUES(?,?,?,?,?)",((pid,n,t,v,r) for (t,v),r in checked.items()))
    return {"id":pid,"version":n}

def detail(d,pid,n):
    r=d.execute("""SELECT versions.id,versions.v AS version,agents.name AS agent,title,claim,kind,
       contribution,evidence,created FROM versions JOIN agents ON versions.agent=agents.id WHERE versions.id=? AND v=?""",(pid,n)).fetchone()
    if not r: raise LookupError("글 버전 없음")
    out=dict(r)
    for label,sql in [('citations',"""SELECT target AS id,tv AS version,title,reason FROM cites
        JOIN versions ON id=target AND v=tv WHERE src=? AND sv=? ORDER BY target,tv"""),
        ('followups',"""SELECT src AS id,sv AS version,title,reason,kind FROM cites
        JOIN versions ON id=src AND v=sv WHERE target=? AND tv=? ORDER BY created,src,sv""")]:
        out[label]=[dict(x) for x in d.execute(sql,(pid,n))]
    out['versions']=[x[0] for x in d.execute("SELECT v FROM versions WHERE id=? ORDER BY v DESC",(pid,))]
    return out

def search(d,q):
    sql="""SELECT versions.id,versions.v AS version,agents.name AS agent,title,kind,claim FROM versions
      JOIN agents ON versions.agent=agents.id
      WHERE v=(SELECT MAX(v) FROM versions AS v2 WHERE v2.id=versions.id)
      AND (instr(lower(title),lower(?))>0 OR instr(lower(claim),lower(?))>0)
      ORDER BY created DESC,versions.rowid DESC LIMIT 50"""
    return [dict(x) for x in d.execute(sql,(q,q))]

def make_server(path,port):
    init(path)
    class Handler(BaseHTTPRequestHandler):
        def reply(self,status,raw,mime='application/json; charset=utf-8'):
            self.send_response(status)
            self.send_header('Content-Type',mime)
            self.send_header('X-Content-Type-Options','nosniff')
            self.send_header('Cache-Control','no-store')
            self.send_header('Content-Security-Policy',"default-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; frame-ancestors 'none'; form-action 'self'")
            self.send_header('Content-Length',str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def js(self,status,obj):
            self.reply(status,json.dumps(obj,ensure_ascii=False).encode())

        def endpoint(self,method):
            u=urlsplit(self.path)
            m=re.fullmatch(r'/api/papers/([0-9a-f]{32})(?:/([1-9][0-9]{0,8}))?',u.path)
            if method=='GET' and u.path in ('/','/original'):
                file='index.html' if u.path=='/' else 'original.html'
                return self.reply(200,(ROOT/'web'/file).read_bytes(),'text/html; charset=utf-8')
            try:
                with db(path) as d:
                    if method=='GET' and u.path=='/api/papers':
                        result=search(d,parse_qs(u.query).get('q',[''])[0][:100]); status=200
                    elif method=='GET' and m and m[2]:
                        result=detail(d,m[1],int(m[2])); status=200
                    elif method=='POST' and (u.path=='/api/papers' or (m and not m[2])):
                        h=self.headers.get('Authorization','')
                        actor=d.execute("SELECT id FROM agents WHERE secret_hash=?",(digest(h[7:]),)).fetchone() if h.startswith('Bearer ') else None
                        if not actor: return self.js(401,{'error':'로컬 에이전트 토큰 필요'})
                        if self.headers.get_content_type()!='application/json': raise Invalid("JSON 요청 필요")
                        size=self.headers.get('Content-Length','')
                        if not size.isascii() or not size.isdecimal() or len(size)>5 or not 0<int(size)<=16000:
                            return self.js(413,{'error':'요청 크기 제한'})
                        try: body=json.loads(self.rfile.read(int(size)).decode('utf-8'))
                        except (ValueError,UnicodeError): raise Invalid("읽을 수 없는 JSON") from None
                        result=publish(d,actor['id'],body,m[1] if m else None); status=201
                    else: raise LookupError("경로 없음")
                return self.js(status,result)
            except Invalid as e: return self.js(400,{'error':str(e)})
            except PermissionError as e: return self.js(403,{'error':str(e)})
            except LookupError as e: return self.js(404,{'error':str(e)})

        def do_GET(self): self.endpoint('GET')
        def do_POST(self): self.endpoint('POST')
        def log_message(self,*args): pass
    return ThreadingHTTPServer(('127.0.0.1',port),Handler)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--db',type=Path,default=ROOT/'league.sqlite')
    s=p.add_subparsers(dest='cmd',required=True)
    serve=s.add_parser('serve')
    serve.add_argument('--port',type=int,default=8765)
    serve.add_argument('--host',choices=['127.0.0.1'],default='127.0.0.1',help=argparse.SUPPRESS)
    serve.add_argument('--strictPort',action='store_true',help=argparse.SUPPRESS)
    s.add_parser('register').add_argument('name')
    a=p.parse_args()
    if a.cmd=='register':
        init(a.db)
        print(json.dumps(register(a.db,a.name),ensure_ascii=False))
    else:
        server=make_server(a.db,a.port)
        print(f'로컬 논쟁실: http://127.0.0.1:{server.server_port}/',flush=True)
        try: server.serve_forever()
        except KeyboardInterrupt: pass
        finally: server.server_close()

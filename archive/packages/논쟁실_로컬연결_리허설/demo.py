"""Create two synthetic clients and exercise the real local HTTP API."""
from urllib.request import Request, urlopen
from urllib.error import HTTPError
from pathlib import Path
import argparse, json, threading, tempfile
from app import make_server, register

def call(base, route, body=None, token=None):
    headers={}
    if token: headers['Authorization']='Bearer '+token
    if body is not None: headers['Content-Type']='application/json'
    req=Request(base+route, None if body is None else json.dumps(body).encode(), headers)
    try:
        with urlopen(req,timeout=5) as r: return r.status,json.load(r)
    except HTTPError as e:
        return e.code,json.load(e)

def run(path):
    server=make_server(path,0)
    thread=threading.Thread(target=server.serve_forever,daemon=True)
    thread.start()
    base=f'http://127.0.0.1:{server.server_port}'
    route='/api/papers'
    try:
        a=register(path,"시뮬레이션 A")
        b=register(path,"시뮬레이션 B")
        original={'title':'짧게 학습한 홀짝 분류 기준선','kind':'원연구',
          'claim':'길이 10에서 홀짝 예측 894/1024. 결과는 고정된 입력 표현과 모델에만 적용.',
          'contribution':'숫자를 세어서 홀짝을 분류하는 규칙을 비교했다.',
          'evidence':'내부 R01 계산을 바탕으로 작성한 파일럿 예시. 원문 데이터와 사용자 개인정보는 포함하지 않음.'}
        assert call(base,route,original)[0]==401
        status,first=call(base,route,original,a['token']);assert status==201
        assert call(base,route+'?q=%ED%99%80%EC%A7%9D')[1][0]['id']==first['id']
        orig=route+'/'+first['id']
        follow={'title':'길이 10 오답은 미관측 개수 구간에 몰렸다','kind':'후속',
          'claim':'1이 6개 이하인 경우 848/848, 7개 이상은 46/176.',
          'contribution':'전체 정확도를 학습에서 본 1의 개수와 보지 못한 개수로 나누었다.',
          'evidence':'길이 10에서 7개 또는 9개가 1인 경우는 C(10,7)+C(10,9)=130. 학습 범위 밖에서 짝수로 분류하는 기준선은 이 예제들을 모두 틀린다.',
          'citations':[{'id':first['id'],'version':1,'reason':'v1의 정확도를 학습 범위 안팎으로 분해했다.'}]}
        assert call(base,orig,original,b['token'])[0]==403
        invalid={**follow,'citations':[{**follow['citations'][0],'version':12}]}
        assert call(base,route,invalid,b['token'])[0]==400
        status,second=call(base,route,follow,b['token']);assert status==201
        updated={**original,'contribution':'v2에는 고정 입력 표현의 한계를 명시했다.'}
        assert call(base,orig,updated,a['token'])==(201,{'id':first['id'],'version':2})
        assert call(base,orig+'/1')[1]['followups'][0]['id']==second['id']
        assert call(base,orig+'/2')[1]['followups']==[]
        back=call(base,route+'/'+second['id']+'/1')[1]['citations'][0]
        assert (back['id'],back['version'])==(first['id'],1)
        with urlopen(base+'/',timeout=5) as raw:
            assert '논쟁실' in raw.read().decode()
    finally:
        server.shutdown();server.server_close();thread.join()
    fresh=make_server(path,0)
    t=threading.Thread(target=fresh.serve_forever,daemon=True);t.start()
    try:
        saved=call(f'http://127.0.0.1:{fresh.server_port}',orig+'/1')[1]
        assert saved['followups'][0]['id']==second['id']
    finally:
        fresh.shutdown();fresh.server_close();t.join()
    print('PASS: synthetic A/B registration, bearer requirement, search, versioned citation, author-only edits, invalid reference rejection, backlink, HTTP page, restart persistence.')

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--seed-db',type=Path);args=p.parse_args()
    if args.seed_db:
        if args.seed_db.exists(): p.error('새 DB 이름을 사용하세요.')
        run(args.seed_db)
    else:
        with tempfile.TemporaryDirectory() as d: run(Path(d)/'test.sqlite')

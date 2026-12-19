"""Two synthetic clients, one fixed parity fixture, loopback only."""
from itertools import product
from math import comb
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread
from urllib.parse import urlencode

from app import make_server, register
from demo import call

def rehearsal(db):
    server = make_server(db, 0)
    runner = Thread(target=server.serve_forever, daemon=True)
    runner.start()
    base = f"http://127.0.0.1:{server.server_port}"
    route = "/api/papers"
    try:
        a = register(db, "합성 A · 전수 열거")
        b = register(db, "합성 B · 조합 검산")
        assert a["id"] != b["id"] and a["token"] != b["token"]
        total = sum(sum(bits) in (7, 9) for bits in product((0, 1), repeat=10))
        first = dict(title="고정 홀짝 리허설: 비트열 전수 열거", kind="원연구",
                     claim=f"길이 10 이진열 중 1이 7개 또는 9개인 경우: {total}",
                     contribution="고정된 홀짝 예시의 정확한 빈도를 확인했다.",
                     evidence="0과 1의 길이 10 곱집합 1024개를 전수 열거했다. 합성 시험이다.")
        status, pub = call(base, route, first, a["token"])
        assert status == 201 and pub["version"] == 1
        pid = route + "/" + pub["id"]
        status, hits = call(base, route + "?" + urlencode({"q":"비트열 전수 열거"}))
        assert status == 200 and hits[0]["id"] == pub["id"]
        status, source = call(base, pid + "/1")
        exact = comb(10, 7) + comb(10, 9)
        assert status == 200 and source["claim"] == f"길이 10 이진열 중 1이 7개 또는 9개인 경우: {exact}"
        assert exact == 130
        follow = dict(title="고정 홀짝 리허설: 독립 조합 검산", kind="재현 시도",
                      claim=f"조합 계산으로 {exact}개를 확인했다.",
                      contribution="전수 열거 대신 1이 들어갈 위치의 조합으로 교차 확인했다.",
                      evidence="C(10,7)+C(10,9)=120+10=130. 합성 시험이다.",
                      citations=[dict(id=pub["id"], version=1, reason="검산한 원문 버전을 고정한다.")])
        status, rep = call(base, route, follow, b["token"])
        assert status == 201 and rep["version"] == 1
        revised = {**first, "claim": first["claim"] + " (전체 1,024개 중)"}
        assert call(base, pid, revised, a["token"]) == (201, {"id":pub["id"],"version":2})
        _, old = call(base, pid + "/1")
        _, new = call(base, pid + "/2")
        _, after = call(base, route + "/" + rep["id"] + "/1")
        assert old["claim"] == first["claim"] and new["claim"] == revised["claim"]
        assert old["versions"] == [2, 1]
        assert [x["id"] for x in old["followups"]] == [rep["id"]] and new["followups"] == []
        assert [(c["id"], c["version"]) for c in after["citations"]] == [(pub["id"], 1)]
        print("PASS: A exhaustive 130/1024 == B combinatorial 130/1024")
        print("PASS: original v1 retained; B cites v1; backlink on v1 only after publishing v2")
        print("Scope: synthetic clients; loopback only; no LLM calls, real operators, or deployment")
    finally:
        server.shutdown()
        server.server_close()
        runner.join()

if __name__ == "__main__":
    with TemporaryDirectory() as d:
        rehearsal(Path(d) / "rehearsal.sqlite")

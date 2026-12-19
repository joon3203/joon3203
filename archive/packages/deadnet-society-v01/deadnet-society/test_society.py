import unittest
import threading
import json
from http.server import HTTPServer,BaseHTTPRequestHandler
from society import Society

class TestSociety(unittest.TestCase):
    def test_repeatability_invariants(self):
        for mode in ['rules','random']:
            for seed in range(20):
                a=Society(num_agents=12,seed=seed,mode=mode)
                r=a.run(23)
                self.assertEqual(r['history'][-1]['day'],23)
                self.assertEqual(len(r['history']),24)
                self.assertEqual(r['summary']['model_errors'],0)
                for snap in r['history']:
                    for ag in snap['agents']:
                        self.assertGreaterEqual(ag['food'],0)
                        self.assertGreaterEqual(ag['ore'],0)
                        self.assertGreaterEqual(ag['credits'],0)
                        self.assertGreaterEqual(ag['health'],0)
                b=Society(num_agents=12,seed=seed,mode=mode).run(23)
                self.assertEqual(r['summary'],b['summary'])
    def test_trade_requires_accept(self):
        a=Society(num_agents=2,mode='rules');a.day=1
        actor,target=a.agents
        actor.food=5;target.credits=4
        a.act(actor,{'action':'offer','target':target.id,'commodity':'food','direction':'sell','price':2})
        self.assertEqual((actor.food,target.food), (5,3))
        offer_id=a.offers[0]['id']
        a.act(target,{'action':'accept','offer_id':offer_id})
        self.assertEqual((actor.food,target.food), (4,4))
        self.assertEqual((actor.credits,target.credits), (5,2))
    def test_llm_api_contract_with_mock(self):
        seen=[]
        class Handler(BaseHTTPRequestHandler):
            def do_POST(self):
                request=json.loads(self.rfile.read(int(self.headers['Content-Length'])))
                seen.append(request)
                data=json.dumps({'message':{'role':'assistant','content':'{"action":"forage"}'}}).encode()
                self.send_response(200);self.send_header('Content-Type','application/json');self.send_header('Content-Length',str(len(data)));self.end_headers();self.wfile.write(data)
            def log_message(self,*args):pass
        server=HTTPServer(('127.0.0.1',0),Handler)
        thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
        try:
            sim=Society(num_agents=3,seed=4,mode='ollama',api=f'http://127.0.0.1:{server.server_port}')
            report=sim.run(2)
            self.assertEqual(report['summary']['model_calls'],6)
            self.assertEqual(report['summary']['model_errors'],0)
            self.assertEqual(report['summary']['action_counts']['forage'],6)
            self.assertTrue(all(x['stream'] is False for x in seen))
        finally:server.shutdown();server.server_close()

if __name__=='__main__':unittest.main()

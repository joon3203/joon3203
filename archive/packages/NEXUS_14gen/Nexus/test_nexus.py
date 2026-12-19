import tempfile,unittest,random,json
from pathlib import Path
import numpy as np
from arena import World,observe
from policy import Net,Agent,features
from nexus import play
from strategy import Strategy

class Core(unittest.TestCase):
    def test_rgb_roundtrip(self):
        rng=random.Random(7)
        for seed in range(5):
            w=World(seed)
            for _ in range(180):
                v=observe(w.frame())
                self.assertEqual(v.t,w.t%22)
                for key in ('hp','cd','incoming','cs','kills','dodges'):
                    self.assertEqual(getattr(w,key),getattr(v,key))
                for j,h in enumerate(w.hp):
                    if h: self.assertEqual(w.x[j],v.x[j])
                w.step([rng.randrange(7),rng.randrange(7)])
                if not min(w.hp[1],w.hp[5]): break

    def test_bad_frame(self):
        with self.assertRaises(ValueError): observe(np.zeros((192,512,3),np.uint8))

    def test_dodge(self):
        w=World()
        w.x[0],w.x[4]=40,60
        w.step([4,6])
        v=w.copy()
        v.step([6,5])
        w.step([6,6])
        self.assertEqual(v.hp[4]-w.hp[4],22)
        self.assertEqual(v.dodges[1],1)

    def test_last_hit(self):
        w=World()
        w.x[0]=50
        w.x[6]=60
        w.hp[6]=11
        w.step([2,6])
        self.assertEqual(w.cs,[1,0])

    def test_tower(self):
        w=World()
        w.x[2]=75
        w.step([6,6])
        self.assertEqual(w.hp[5],96)

    def test_horizon(self):
        a=Agent(0,Net(),3)
        a.act(World().frame())
        self.assertEqual(len(a.trace),3)

    def test_mirror(self):
        net=Net()
        a=play(net,100,[3,0],180,True)[2]
        b=play(net,100,[0,3],180,True)[2]
        self.assertEqual(len(a),len(b))
        for u,v in zip(a,b):
            self.assertEqual(u['a'],v['a'][::-1])
            self.assertEqual(u['hp'],v['hp'][4:]+v['hp'][:4])

    def test_selfplay(self):
        self.assertEqual(play(Net(),12,[3,3],90)[0]['result'],0)

    def test_strategy(self):
        for word,expected in [('reset','reset'),('invalid','push')]:
            llm=Strategy(generate=lambda prompt:word)
            llm.request(World(),0)
            llm.job.result(timeout=2)
            self.assertEqual(llm.poll('push'),expected)
            llm.close()

    def test_torch(self):
        try: import torch
        except ImportError: self.skipTest('optional torch')
        a,b=Net(),Net('torch')
        for f in np.random.default_rng(12).random((100,10)):
            np.testing.assert_allclose(a(f),b(f),atol=3e-5)

class Footage(unittest.TestCase):
    def test_video(self):
        try: import cv2
        except ImportError: self.skipTest('optional OpenCV')
        from vision import analyze
        with tempfile.TemporaryDirectory() as tmp:
            src=str(Path(tmp)/'sample.avi')
            out=cv2.VideoWriter(src,cv2.VideoWriter_fourcc(*'MJPG'),10,(960,540))
            labels={}
            for i in range(12):
                img=np.zeros((540,960,3),np.uint8)
                x=100+i*2
                img[60:66,x:x+48]=(0,0,240)
                img[280:286,400:440]=(0,240,0)
                out.write(img)
                labels[i]=[dict(color='red',box=[x,60,48,6]),dict(color='green',box=[400,280,40,6])]
            out.release()
            p=Path(tmp)/'truth.json'
            p.write_text(json.dumps(labels))
            result=analyze(src,tmp,labels=p)
            self.assertEqual(result['metrics']['tp'],24)
            self.assertEqual(result['metrics']['fp'],0)
            self.assertEqual(result['frames'][0]['bars'][0]['id'],result['frames'][-1]['bars'][0]['id'])

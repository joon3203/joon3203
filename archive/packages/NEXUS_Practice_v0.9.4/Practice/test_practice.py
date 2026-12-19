import unittest,tempfile
from pathlib import Path
import numpy as np
from policy import *
from mac_input import Mac,Window,coordinates
from nexus_mac import names,iteration

def sample(t=113,human=True):
    return {'gameData':dict(mapNumber=11,gameTime=t,gameMode='CLASSIC'),
            'activePlayer':dict(riotId='me#123',championStats=dict(currentHealth=450,maxHealth=500)),
            'allPlayers':[dict(isBot=False,isDead=False,team='ORDER',riotId='me#123',championName='Test',scores=dict(creepScore=5,kills=0,deaths=0)),
                          dict(isBot=not human,team='CHAOS',riotId='friend#321')]}

def view():
    f=np.zeros((810,1440,3),np.uint8)
    f[320:328,672:760]=(20,206,50)
    f[370:375,832:865]=(20,30,220)
    return f

IDS={'me#123','friend#321'}
class Mock:
    def __init__(self):self.commands=[]
    def capture(self):return view()
    def click(self,c):self.commands.append(c)

class Practice(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.path=Path(self.tmp.name)/'policy.json'
    def test_both(self):
        check(sample(),IDS)
        check(sample(human=False))
    def test_extra_human(self):
        with self.assertRaises(Stop):check(sample())
    def test_bad_list(self):
        for ids in [{'me#123','other#1'},IDS|{'more#1'}]:
            with self.assertRaises(Stop):check(sample(),ids)
    def test_missing(self):
        d=sample()
        del d['allPlayers'][1]['isBot']
        with self.assertRaises(Stop):check(d,IDS)
    def test_dead(self):
        d=sample()
        d['allPlayers'][0]['isDead']=True
        with self.assertRaises(Stop):check(d,IDS)
    def test_unsupported_map(self):
        d=sample()
        d['gameData']['mapNumber']=12
        with self.assertRaises(Stop):check(d,IDS)
    def test_team(self):
        d=sample()
        d['allPlayers'][1]['team']='ORDER'
        with self.assertRaises(Stop):check(d,IDS)
    def test_time(self):
        with self.assertRaises(Stop):same_game(check(sample(),IDS),check(sample(100),IDS))
    def test_list(self):
        self.path.write_text('me#123\nfriend#321\n')
        self.assertEqual(names(self.path),IDS)
    def test_location(self):
        s=check(sample(),IDS)
        cmd,_=locate(view(),s,0)
        self.assertEqual(cmd.kind,'attack')
        self.assertAlmostEqual(cmd.x*1440,852,delta=3)
        self.assertAlmostEqual(cmd.y*810,406,delta=3)
    def test_retreat(self):
        d=sample()
        d['activePlayer']['championStats']['currentHealth']=110
        cmd,_=locate(view(),check(d,IDS),0)
        self.assertEqual(cmd.kind,'retreat')
        self.assertLess(cmd.x,.5)
    def test_blank(self):
        self.assertIsNone(locate(view()*0,check(sample(),IDS),1)[0])
    def test_coords(self):
        self.assertEqual(coordinates(Window(1,2,-1600,100,1440,810),Command('attack',.5,.5)),(-880,505))
    def test_learning(self):
        m=Learner(self.path,'Test')
        m.update(check(sample(),IDS))
        m.events=4
        d=sample(122)
        d['allPlayers'][0]['scores']['creepScore']+=2
        self.assertEqual(m.update(check(d,IDS)),2)
        self.assertEqual(Learner(self.path,'Test').arms[0],[1,2])
    def test_flow(self):
        for armed in (True,False):
            mac=Mock()
            s=check(sample(),IDS)
            cf=Confirm()
            m=Learner(self.path,'Test')
            for i in range(2):
                iteration(mac,lambda:sample(114+i),IDS,s,m,cf,36,armed)
            self.assertEqual(len(mac.commands),int(armed))
            with self.assertRaises(Stop):
                iteration(mac,lambda:sample(116,False),IDS,s,m,cf,36,armed)
            self.assertEqual(len(mac.commands),int(armed))
    def test_event_sequence(self):
        class Quartz:
            kCGEventMouseMoved=1
            kCGEventRightMouseDown=2
            kCGEventRightMouseUp=3
            kCGMouseButtonRight=1
            kCGMouseButtonLeft=0
            def CGEventCreateMouseEvent(self,src,t,p,b):return t
            def CGEventSetFlags(self,*args):pass
            def CGEventPostToPid(self,pid,ev):self.log.append((pid,ev))
        m=Mac.__new__(Mac)
        m.window=Window(1234,1,0,0,1440,810)
        m.armed=True
        m.q=Quartz()
        m.q.log=[]
        m.guard=lambda:None
        m.click(Command('attack',.45,.5))
        self.assertEqual(m.q.log,[(1234,1),(1234,2),(1234,3)])
        m.armed=False
        with self.assertRaises(Stop):m.click(Command('attack',.45,.5))

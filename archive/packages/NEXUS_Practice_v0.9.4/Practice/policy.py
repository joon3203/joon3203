"""Local practice controller. All targeting uses image coordinates."""
import json, math
from pathlib import Path
from dataclasses import dataclass
import cv2
import numpy as np

class Stop(Exception): pass

@dataclass(frozen=True)
class State:
    player:str
    team:str
    champion:str
    seconds:float
    hp:float
    cs:int
    kills:int
    deaths:int

def check(data,roster_ids=None):
    meta=data['gameData']
    if meta['gameMode'] not in ('PRACTICETOOL','CLASSIC') or meta['mapNumber']!=11:
        raise Stop('소환사의 협곡 연습 또는 사용자 설정 경기만 지원합니다.')
    roster=data['allPlayers']
    if any(type(p.get('isBot')) is not bool for p in roster):
        raise Stop('봇 정보를 확인할 수 없습니다.')
    people=[p for p in roster if not p['isBot']]
    active=data['activePlayer']
    if roster_ids is None:
        if len(people)!=1: raise Stop('다른 사람 감지. 합의한 내전은 사전 명단을 사용하세요.')
        p=people[0]
    else:
        ids=[m.get('riotId') for m in people]
        if len(ids)!=len(roster_ids) or set(ids)!=set(roster_ids) or len(ids)<2 or any(not x or '#' not in x for x in ids):
            raise Stop('내전 명단이 일치하지 않습니다. 입력 중단.')
        if active.get('riotId') not in ids: raise Stop('내전 본인 정보 없음')
        p=people[ids.index(active['riotId'])]
    uid=p.get('riotId') or p.get('summonerName')
    if not uid or uid!=(active.get('riotId') or active.get('summonerName')):
        raise Stop('본인 확인 실패')
    if p.get('isDead') is not False: raise Stop('캐릭터 사망 또는 상태 미확인')
    team=p['team']
    if team not in ('ORDER','CHAOS') or not any((roster_ids is not None or q['isBot']) and q['team'] in ('ORDER','CHAOS') and q['team']!=team for q in roster):
        raise Stop('상대 팀을 확인할 수 없습니다.')
    stats=active['championStats']
    hp=stats['currentHealth']/stats['maxHealth']
    s=p['scores']
    if not 0<hp<=1.01 or not 0<=meta['gameTime']<86400: raise Stop('잘못된 경기 데이터')
    if any(e.get('EventName')=='GameEnd' for e in data.get('events',{}).get('Events',[])):
        raise Stop('경기 종료')
    return State(uid,team,p['championName'],meta['gameTime'],hp,s['creepScore'],s['kills'],s['deaths'])

def same_game(a,b):
    if (a.player,a.team,a.champion)!=(b.player,b.team,b.champion) or not 0<=b.seconds-a.seconds<5:
        raise Stop('경기 또는 시간 변경')

@dataclass
class Bar:
    x:float
    y:float
    w:int
    h:int

def bars(img):
    h,w=img.shape[:2]
    # Normalize all images to 1440 pixels across. Avoid bottom HUD and edge panels.
    im=cv2.resize(img,(1440,round(h*1440/w)),interpolation=cv2.INTER_AREA)
    H=len(im)
    hue,s,v=cv2.split(cv2.cvtColor(im,cv2.COLOR_BGR2HSV))
    ok=(s>78)&(v>76)
    ok[:int(.10*H)]=False;ok[int(.80*H):]=False
    ok[:,:120]=False;ok[:,1320:]=False
    def segments(mask):
        mask=(ok&mask).astype('uint8')
        mask=cv2.morphologyEx(mask,cv2.MORPH_CLOSE,np.ones((1,5),np.uint8))
        mask=cv2.morphologyEx(mask,cv2.MORPH_OPEN,np.ones((2,8),np.uint8))
        boxes=[]
        for c in cv2.findContours(mask,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_SIMPLE)[0]:
            x,y,b,d=cv2.boundingRect(c)
            if 8<=b<=142 and 2<=d<=15 and b>=3*d and cv2.countNonZero(mask[y:y+d,x:x+b])>.62*b*d:
                boxes.append(Bar(x,y,b,d))
        return boxes
    return H,segments((hue>=35)&(hue<=84)),segments((hue<=11)|(hue>=171)),segments((hue>=90)&(hue<=124))

class Learner:
    """Three-arm UCB bandit. Reward is attributed to a short window of actions."""
    def __init__(self,path,champion):
        self.path=Path(path)
        self.champion=champion
        self.db=json.loads(self.path.read_text()) if self.path.exists() else {}
        self.arms=self.db.setdefault(champion,[[0,0.] for _ in range(3)])
        self.arm=0
        self.start=None
        self.events=0
    def choose(self):
        n=sum(a for a,_ in self.arms)
        return max(range(3),key=lambda j: (self.arms[j][1]/self.arms[j][0]+math.sqrt(2*math.log(n+1)/self.arms[j][0])) if self.arms[j][0] else math.inf)
    def update(self,state):
        reward=None
        if self.start and state.seconds-self.start.seconds<8:return None
        if self.start and self.events>=3:
            a=self.start
            reward=round((state.cs-a.cs)+3*(state.kills-a.kills)-6*max(0,a.hp-state.hp),4)
            self.arms[self.arm][0]+=1
            self.arms[self.arm][1]+=reward
            tmp=self.path.with_suffix('.tmp')
            tmp.write_text(json.dumps(self.db,indent=2))
            tmp.replace(self.path)
        self.arm=self.choose()
        self.start=state
        self.events=0
        return reward

@dataclass(frozen=True)
class Command:
    kind:str
    x:float
    y:float

def locate(frame,state,arm,offset=36):
    H,greens,reds,blues=bars(frame)
    own=[b for b in greens if abs(b.x+48-720)<113 and H*.24<b.y<H*.56 and b.h>=4 and b.w>=15]
    if len(own)!=1: return None,'아군 녹색 체력바 불명확'
    if len(reds)>24:return None,'과다 검출'
    pos=(720,H*.5)
    candidates=[]
    for b in reds:
        large=b.w>58 or b.h>=7
        x=b.x+(48 if large else 20)
        y=b.y+(offset*2 if large else offset)
        d=math.dist(pos,(x,y))
        if d<=325 and .16*H<y<.76*H: candidates.append((x,y,d,b.w,large))
    if not candidates:return None,'시야 내 적색 대상 없음'
    def command(kind,x,y):
        if 220<x<1220 and H*.16<y<H*.76:return Command(kind,x/1440,y/H),kind
        return None,'안전 영역 밖'
    closest=min(candidates,key=lambda a:a[2])
    sign=1 if state.team=='ORDER' else -1
    def retreat():
        return command('retreat',720-sign*153,H*.5+sign*95)
    if state.hp<(.50,.38,.30)[arm]:return retreat()
    mobs=[c for c in candidates if not c[4]]
    heroes=[c for c in candidates if c[4]]
    if heroes and min(c[2] for c in heroes)<105 and not mobs:return retreat()
    target=min(mobs,key=lambda a:(a[3]+.08*a[2])) if mobs else closest
    x,y,d,_,large=target
    if d<(180,215,246)[arm]: return command('attack',x,y)
    if not blues or not mobs:return None,'전진 보류'
    return command('advance',720+(x-720)*.35,H*.5+(y-H*.5)*.35)

class Confirm:
    def __init__(self): self.prev=None
    def accept(self,cmd):
        prev,self.prev=self.prev,cmd
        return bool(cmd and prev and cmd.kind==prev.kind and math.hypot(cmd.x-prev.x,cmd.y-prev.y)<.045)

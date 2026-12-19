# v13i: 일부 순수 함수와 경계값만 검증한다. 엔진 실행을 대체하지 않는다.
import re, subprocess as sp, tempfile, struct
from pathlib import Path
def get(f):return Path('src/'+f+'.luau').read_text()
def section(f,a,b):
 s=get(f)
 return s[s.index(a):s.index(b,s.index(a))]
def strip(s):return re.sub(r': (string\??|number|boolean|Player|Session)\b\??','',s)
def run(src):
 with tempfile.TemporaryDirectory() as d:
  p=Path(d)/'mock.lua'
  p.write_text(src)
  sp.run(['texlua',str(p)],check=True)
conf=section('Shared/Config','Scores = {','Music = {')
code='''local Config={Game={Map={Dome={B1Y=-136}},'''+conf+'''}}
local workspace={GetServerTimeNow=function() return 100 end}
local function rootPos(p) return p end
local sessions={}
local notifyRemote={FireClient=function() end}
local karaokeFolder={SetAttribute=function(self,k,v) self[k]=v end}
'''+strip(section('Server/Social/VenueService','local function inside','function VenueService.OnPrompt'))+'''
for i=1,5 do
 local room="B1-"..i
 local x=(i-3)*24
 local a={X=x,Y=-133,Z=-92}
 local b={X=x+1,Y=-133,Z=-90}
 assert(inside(a,room))
 for _,p in ipairs({{X=x+11,Y=-133,Z=-90},{X=x,Y=-102,Z=-90},{X=x,Y=-133,Z=-81},{X=x,Y=-133,Z=-103}}) do
  assert(not inside(p,room))
  choose(p,room,1)
  assert(not sessions[room])
 end
 choose(a,room,1)
 assert(karaokeFolder[room.."_Track"]==1 and karaokeFolder[room.."_Epoch"]==103)
 choose(b,room,0)
 choose(b,room,2)
 assert(sessions[room].host==a and karaokeFolder[room.."_Track"]==1)
 choose(a,room,0)
 assert(karaokeFolder[room.."_Track"]==2 and sessions[room].host==b)
 assert(sessions[room].finish==103+148)
 choose(b,room,0)
 assert(sessions[room]==nil)
 for id=1,6 do
  choose(a,room,id)
  assert(sessions[room].finish==103+Config.Game.Scores[id].Seconds)
  choose(b,room,3)
  choose(a,room,4)
  assert(sessions[room].nextId==3)
  choose(a,room,0)
  assert(sessions[room].host==b and karaokeFolder[room.."_Track"]==3)
  choose(b,room,0)
 end
end
local attrs={}
local function lp() return {GetAttribute=function(self,k) return attrs[k] end} end
'''+strip(section('Client/ShopUi','local function ownsFast','-- 화면 갱신'))+strip(section('Client/ShopUi','local function blockReason','local function offer'))+'''
assert(blockReason("FastDay")=="PricePending")
for n=0,15 do
 local fast,uniform,bundle,day=n%2==1,n%4>=2,n%8>=4,n>=8
 attrs={Park_OwnBundle=bundle,Park_OwnFast=fast or bundle,Park_OwnPremium=uniform or bundle,Park_FastUntil=day and 101 or 100}
 assert((blockReason("FastDay")~=nil)==(fast or day or bundle))
 assert((blockReason("FastPass")~=nil)==(fast or day or bundle))
 assert((blockReason("PremiumUniforms")~=nil)==(uniform or bundle))
 assert((blockReason("RomanceBundle")~=nil)==(fast or day or uniform or bundle))
 assert(blockReason("Donate10")==nil)
end
print("노래방 5실, 상점 16개 조합 통과")
'''
run(code)
ko,en=get('Shared/Strings').split('\n	ko = {')[1],get('Shared/Strings').split('\n	ko = {')[0]
def keys(s):return set(re.findall(r'^\s*(\w+) = "',s,re.M))
assert keys(ko)==keys(en)
import math
cfg=get('Shared/Config')
assert 'FloorY = { 0, -34, -68, -102 }' in cfg and 'B1Y = -136' in cfg
assert all("Song"+str(k) in keys(ko) for k in range(1,7))
assert len(set(re.findall(r'AssetId = (\d+)',conf)))==6
source=get("Server/Map/RideMap")
def numbers(key): return list(map(int,re.search('local '+key+r' = \{ ([0-9, -]+) \}',source)[1].split(',')))
parent=numbers('previous')
route=numbers('route')
assert len(parent)==88 and len(route)==53
def pos(i):return (118+12*(i%11),98.25+12.5*(i//11))
def joined(i,j):return parent[i]==j or parent[j]==i
for i in range(88):
 seen=set()
 while i!=0:
  assert i not in seen and 0<=i<88
  seen.add(i)
  assert math.dist(pos(i),pos(parent[i])) in [12,12.5]
  i=parent[i]
assert route[0]==0 and route[-1]==10 and len(set(route))==53
assert all(joined(i,j) for i,j in zip(route,route[1:]))
print('미로 전실 연결 및 정답 경로 통과',sum(math.dist(pos(i),pos(j)) for i,j in zip(route,route[1:])))
# 네 모서리와 인접 면이 같은 끝점을 쓰며 각 띠의 넓이가 양수인지 검사한다.
def area(poly):
 return sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(poly,poly[1:]+poly[:1]))/2
for x,z,c,half in [(90,62,18,7),(86,58,21.2,5)]:
 ring=[(x-c,z),(c-x,z),(-x,z-c),(-x,c-z),(c-x,-z),(x-c,-z),(x,c-z),(x,z-c)]
 def unit(a,b):return complex(b[0]-a[0],b[1]-a[1])/math.dist(a,b)
 def edge(i,width):
  a=unit(ring[i-1],ring[i]);b=unit(ring[i],ring[(i+1)%8]);n=1j*(a+b)/abs(a+b)
  u=complex(*ring[i])+n*width/(n.conjugate()*1j*a).real
  return u.real,u.imag
 for a,b in [(-half-.55,-half),(-half,half),(half,half+.55)]:
  strips=[[edge(i,a),edge((i+1)%8,a),edge((i+1)%8,b),edge(i,b)] for i in range(8)]
  assert min(map(area,strips))>0
  assert abs(sum(map(area,strips))-(area([edge(i,a) for i in range(8)])-area([edge(i,b) for i in range(8)])))<1e-5
print('팔각 회랑 두 단면의 면적 검사 통과')
for w,h in [(320,560),(375,640),(390,800),(430,880),(568,240),(667,290),(740,315),(844,340),(1024,704)]:
 bottom=max(8,min(116,h-166))
 y=max(4,min(h*.28,h-bottom-155))
 assert y+46<h-bottom-101
 for k in range(1,6):
  x=w*(.5+.095*(k%3-1))-64
  assert 0<=x and x+128<=w
print('모바일 탑승 버튼 9개 화면, 양언어 키',len(keys(ko)))
assert 'PromptGamePassPurchase(' not in get('Server/Rides/RideService')
assert 'FacadeHole' not in get('Server/Map/RideMap')
assert all(k not in get('Server/Map/Kit')+get('Server/Map/Dome') for k in ['"RinkBlock"','"RailBlock"','"FenceBlock"'])
for f in Path('src').rglob('*.luau'):
 s=f.read_text()
 if 'v13i' not in s:continue
 assert s.startswith('--!strict')
 t=re.sub(r'--\[\[.*?\]\]|--[^\n]*|"(?:\\.|[^"\\])*"|\x27(?:\\.|[^\x27\\])*\x27','',s,flags=re.S)
 stack=[]
 for c in t:
  if c in '([{':stack.append(c)
  if c in ')]}':assert stack.pop()=='([{'[')]}'.index(c)],f
 assert not stack,f
print('구조 검사 통과')

# v13h: 일부 순수 함수와 경계값만 검증한다. 엔진 실행을 대체하지 않는다.
import re, subprocess as sp, tempfile, struct
from pathlib import Path
def get(f):return Path('src/'+f+'.luau').read_text()
def section(f,a,b):
 s=get(f)
 return s[s.index(a):s.index(b,s.index(a))]
def strip(s):return re.sub(r': (string\??|number|boolean|Player)\b\??','',s)
def run(src):
 with tempfile.TemporaryDirectory() as d:
  p=Path(d)/'mock.lua'
  p.write_text(src)
  sp.run(['texlua',str(p)],check=True)
conf=section('Shared/Config','Scores = {','Music = {')
code='''local Config={Game={Map={Dome={B1Y=-96}},'''+conf+'''}}
local workspace={GetServerTimeNow=function() return 100 end}
local function rootPos(p) return p end
local sessions={}
local notifyRemote={FireClient=function() end}
local karaokeFolder={SetAttribute=function(self,k,v) self[k]=v end}
'''+strip(section('Server/Social/VenueService','local function inside','function VenueService.OnPrompt'))+'''
for i=1,5 do
 local room="B1-"..i
 local x=(i-3)*24
 local a={X=x,Y=-93,Z=-92}
 local b={X=x+1,Y=-93,Z=-90}
 assert(inside(a,room))
 for _,p in ipairs({{X=x+11,Y=-93,Z=-90},{X=x,Y=-70,Z=-90},{X=x,Y=-93,Z=-81},{X=x,Y=-93,Z=-103}}) do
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
 assert(karaokeFolder[room.."_Track"]==nil)
 choose(b,room,2)
 assert(math.abs(sessions[room].finish-103-128*30/132)<.001)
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
for i,name in enumerate(['SnowPost','NightLine'],1):
 for j in range(1,9): assert f'Verse{i}_{j}' in keys(ko)
 bpm=int(re.findall('Bpm = (\\d+)',conf)[i-1])
 assert len(re.findall(r'Notes = \{(.*?)\}',conf)[i-1].split(','))==128
 assert len(re.findall(r'Bass = \{(.*?)\}',conf)[i-1].split(','))==16
 data=sp.check_output(['ffmpeg','-v','error','-i',name+'.mp3','-f','s16le','-ar','44100','-ac','2','-'])
 dur=len(data)/176400
 peak=max(abs(x[0]) for x in struct.iter_unpack('<h',data))
 assert abs(dur-3840/bpm)<0.002 and 10000<peak<32767
 print(name,round(dur,3),peak)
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
 if 'v13h' not in s:continue
 assert s.startswith('--!strict')
 t=re.sub(r'--\[\[.*?\]\]|--[^\n]*|"(?:\\.|[^"\\])*"|\x27(?:\\.|[^\x27\\])*\x27','',s,flags=re.S)
 stack=[]
 for c in t:
  if c in '([{':stack.append(c)
  if c in ')]}':assert stack.pop()=='([{'[')]}'.index(c)],f
 assert not stack,f
print('구조 검사 통과')

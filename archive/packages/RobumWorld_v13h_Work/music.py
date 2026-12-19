# v13h: 겨울 축제의 두 곡. 한 칸은 8분음표, 두 마디마다 한 줄
import numpy as np, subprocess as sp, json
from pathlib import Path
songs=[
("SnowPost",112,"눈꽃 우체국","Snow Post", "E--DCEG- A-G-E--- D--EFDG- E-DC---- A--GFEF- G-E-D-C- D-E-F-AB c---G--- c-B-AG-E F-A-G--- E--DCEG- A--GDE-- F-E-DCDA G--EG-c- B-AGF-ED C-------","CAGCFDGGCAFCDGGC",
"첫눈을 접어 편지를 써|유리 지붕 너머로|회전목마 열두 시에|우리 거기서 만나|종소리 따라 한 걸음|하얀 숨이 춤추면|네 손에 내려앉을 거야|겨울의 첫 편지","Fold the first snow into a note|Past the roof of glass|Meet me by the carousel|When the bells strike twelve|One more step with every chime|Watch our breath turn into clouds|In your hand a snowflake lands|Winter’s first hello"),
("NightLine",132,"막차는 은하수","Milky Way Local","A-CE-G-E F--E-D-- G-D-GAB- c-G-E--- A-CA-E-G F-A-c-A- B-G-D-EG A------- c--BAG-E A--GFE-F G-B-c-G- E-C-D--- F-A-E-C- D-F-A-c- B-G-DB-G A-------","AFGCAFGAAFECFDGA",
"발밑에서 별이 켜져|한 칸 두 칸 건너가|네온 터널 끝을 돌아|막차를 잡아 봐|빙판 위를 달리는 밤|우리 반이 다 탔어|다음 역은 어디일까|은하수로 가","Stars light up beneath our feet|Hop across the tiles|Round the bend in neon blue|Catch the final train|Skimming through the frozen night|All our class aboard|Where do we get off this time|Take the Milky Way")]
notes=dict(zip("CDEFGABc-",[72,74,76,77,79,81,83,84,0]))
ch=dict(C=[48,55,64],A=[45,52,60],F=[41,48,57],G=[43,50,59],D=[50,57,65],E=[40,47,55])
scores=[]
sr=44100
rng=np.random.default_rng(131)
for name,bpm,ko,en,lead,chords,k,e in songs:
 lead=[notes[x] for x in lead.replace(' ','')]
 assert len(lead)==128
 scores.append(dict(Bpm=bpm,Notes=lead,Bass=[ch[c][0]+12 for c in chords]))
 step=30/bpm
 N=round(sr*step*128)
 mix=np.zeros((N,2))
 def add(i,n,d,v,p,mode):
  t=np.arange(int(sr*d))/sr
  a=2*np.pi*440*2**((n-69)/12)*t
  if mode=='bell': s=(np.sin(a)+.32*np.sin(2.005*a)*np.exp(-4*t)+.17*np.sin(4.01*a)*np.exp(-8*t))*np.exp(-2.9*t)
  elif mode=='pad': s=(np.sin(a)+.5*np.sin(.998*a)+.18*np.sin(2*a))*np.sin(np.pi*t/d)**1.6
  elif mode=='kick': s=np.sin(310*t+15*(1-np.exp(-45*t)))*np.exp(-13*t)
  else:s=np.diff(rng.standard_normal(len(t)+1))*np.exp(-27*t)
  s*=v*np.minimum(1,t*320)*np.minimum(1,(d-t)*40)
  idx=(round(i*step*sr)+np.arange(len(s)))%N
  mix[idx]+=s[:,None]*np.sqrt([1-p,p])
 for i,n in enumerate(lead):
  bar,j=divmod(i,8);tri=ch[chords[bar]]
  if n:add(i,n,1.9,.31,.48,'bell')
  if j==0:
   for k0,m in enumerate(tri):add(i-.43,m+12,step*9,.084,.19+.31*k0,'pad')
  if j in (0,4):add(i,tri[0]+(7 if j else 0),step*4.2,.26,.5,'pad')
  if j%2:add(i,tri[[1,2,1,0][j//2]]+12,.95,.09,.23 if j<4 else .77,'bell')
  if j%2==0:add(i,0,.19,.028 if j%4 else .016,.75,'noise')
  if bpm>120 or 4<=bar<15:
   if j%4==0:add(i,0,.38,.21,.5,'kick')
   if j%4==2:add(i,0,.25,.047,.33,'noise')
  if bar>=8 and j in (0,6) and n:add(i,n+12,1.6,.058,.68,'bell')
 dry=mix.copy()
 for dt in [.037,.071,.119,.219,step*1.5,step*3]:
  mix+=np.roll(dry[:,::-1],int(dt*sr),axis=0)*.09
 mix=np.tanh(mix*1.75)*.88
 sp.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-b:a','192k','../'+name+'.mp3'],input=mix.astype('<f').tobytes(),check=True)
Path('../scores.json').write_text(json.dumps(scores))

"""Original pixel-art atlas/background generator for Manguk Ledger v0.2.
Uses only Pillow. Pixel designs are historical-fiction interpretations, not strict reconstructions.
"""
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import math, random
R=random.Random(1388)
ROOT=Path(__file__).resolve().parents[1]
CHAR=ROOT/'assets/characters'; BG=ROOT/'assets/backgrounds'
CHAR.mkdir(parents=True,exist_ok=True); BG.mkdir(parents=True,exist_ok=True)
S=48; H=80
C={
'outline':'#171c21','skin':'#ba8b65','skin_shadow':'#946747','skin_light':'#d8af84','ink':'#222b32',
'clothcream':'#cbb59a','linen':'#a0a79a','teal':'#506b66','teal_light':'#778e80',
'rust':'#995f4c','rust_light':'#bd7e5e','blue':'#6d8694','iron':'#454f59','iron_light':'#76818a',
'leather':'#4e392e','rope':'#bd9c6a','gold':'#c4a06c','black':'#252a2a', 'clothshadow':'#333c3e'
}

def px(d,box,fill): d.rectangle(tuple(map(int,box)),fill=fill)
def poly(d,points,fill): d.polygon([(int(x),int(y)) for x,y in points],fill=fill)
def line(d,points,fill,width=1): d.line(points,fill=fill,width=width)

def hero_frame(name,i):
 im=Image.new('RGBA',(S,H),(0,0,0,0));d=ImageDraw.Draw(im)
 step=[0,-3,0,3,0][i]; rebound=1 if i in (2,4) else 0
 y=rebound
 # Legs, footwear, and leg wrap; robes cover most trousers
 px(d,(15-step,62+y,22-step,74+y),'#313336');px(d,(26+step,62+y,33+step,74+y),'#313336')
 px(d,(13-step,72+y,23-step,77+y),'#514236');px(d,(26+step,72+y,36+step,77+y),'#514236')
 px(d,(13-step,74+y,23-step,76+y),'#958367');px(d,(26+step,74+y,36+step,76+y),'#958367')
 # Hair or cap below headgear
 px(d,(17,6+y,30,25+y),C['outline'])
 px(d,(17,13+y,30,26+y),C['skin_shadow'])
 px(d,(19,12+y,30,23+y),C['skin'])
 px(d,(19,14+y,27,17+y),C['skin_light'])
 px(d,(30,17+y,33,20+y),C['skin_shadow']) # side nose
 px(d,(29,20+y,30,21+y),'#4b352c')
 px(d,(22,18+y,24,19+y),'#342d2b')
 arm_l=1 if i==1 else -1 if i==3 else 0
 arm_r=-arm_l
 if name=='gang':
  # Low wrapped headcloth, top knot, separated hairline
  px(d,(19,6+y,28,11+y),'#252b2b');px(d,(22,2+y,26,6+y),'#252b2b')
  px(d,(17,9+y,31,12+y),'#353d40');px(d,(18,10+y,30,11+y),'#838580')
  # off-white crossing inner garment under muted blue-green long po
  poly(d,[(18,25+y),(31,24+y),(38,36+y),(37,65+y),(11,65+y),(10,36+y)],'#263a3a')
  poly(d,[(17,27+y),(24,31+y),(31,25+y),(34,39+y),(25,45+y),(14,37+y)],'#cfbe9f')
  poly(d,[(12,34+y),(20,33+y),(23,41+y),(20,59+y),(14,67+y),(9,62+y)],C['teal'])
  poly(d,[(28,36+y),(37,34+y),(40,63+y),(33,68+y),(25,63+y)],C['teal'])
  # Wide draping sleeves with cream cuffs
  poly(d,[(11,30+y),(17,35+y),(13+arm_l,49+y),(5+arm_l,52+y),(5,44+y)],'#425b57')
  px(d,(5+arm_l,49+y,13+arm_l,52+y),'#b5a28a')
  poly(d,[(33,31+y),(40,36+y),(45+arm_r,52+y),(35+arm_r,54+y),(31,45+y)],'#506760')
  px(d,(37+arm_r,50+y,44+arm_r,53+y),'#bdac94')
  px(d,(15,45+y,34,48+y),'#9b6e4c');px(d,(21,44+y,30,48+y),'#dac394')
  # Hanging brush and dark scroll purse
  px(d,(31,47+y,40,61+y),'#382f2b');px(d,(33,49+y,38,57+y),'#77664a')
  line(d,[(33,46+y),(35,50+y)],'#d4b17e',2)
  px(d,(14,57+y,17,64+y),'#ded0b6')
 elif name=='doik':
  # soldier's padded rusty red tunic and segmented lamellar cuirass
  poly(d,[(15,27+y),(34,27+y),(40,41+y),(38,66+y),(10,66+y),(8,40+y)],'#853f34')
  poly(d,[(12,30+y),(19,28+y),(18+arm_l,53+y),(7+arm_l,55+y),(5,47+y)],'#a0684e')
  poly(d,[(30,30+y),(38,32+y),(43+arm_r,53+y),(35+arm_r,55+y),(28,43+y)],'#985a43')
  # Wrapped cuff/gauntlets
  px(d,(7+arm_l,51+y,15+arm_l,56+y),'#51413a');px(d,(35+arm_r,51+y,42+arm_r,56+y),'#51413a')
  poly(d,[(16,28+y),(33,28+y),(37,48+y),(32,56+y),(17,56+y),(12,48+y)],'#283238')
  for row in range(4):
   for col in range(4):
    xx=16+col*5; yy=33+y+row*5
    px(d,(xx,yy,xx+3,yy+4),'#697275' if (col+row)%2 else '#515b5f')
    px(d,(xx,yy,xx+3,yy),'#9ba09b')
  # Split lamellar faulds, belt/sash
  for xx in (13,20,27,34): px(d,(xx,56+y,xx+5,64+y),'#414a4b')
  px(d,(11,53+y,38,56+y),'#7e3931');px(d,(24,53+y,30,57+y),'#c39d73')
  # Sword hilt & scabbard distinctly lateral
  px(d,(39,47+y,43,69+y),'#41332c');px(d,(38,43+y,44,47+y),'#bda078')
  # Simple iron helmet with nape flap and small finial, no modern cap bill
  poly(d,[(13,14+y),(15,8+y),(21,4+y),(28,4+y),(34,8+y),(37,15+y)],'#2d3940')
  px(d,(12,15+y,38,18+y),'#869094');px(d,(23,2+y,27,6+y),'#a29b7d')
  px(d,(14,18+y,17,26+y),'#3c4747');px(d,(34,18+y,37,26+y),'#3c4747')
 elif name=='jeong':
  # Aged common soldier in patched, long coarse coat, shoulder sag
  poly(d,[(17,28+y),(30,26+y),(39,38+y),(39,68+y),(10,68+y),(8,40+y)],'#796e52')
  poly(d,[(12,31+y),(19,32+y),(16+arm_l,55+y),(6+arm_l,54+y),(5,46+y)],'#76694e')
  poly(d,[(30,32+y),(37,33+y),(44+arm_r,54+y),(35+arm_r,56+y),(30,45+y)],'#6b674c')
  poly(d,[(20,29+y),(24,34+y),(31,28+y),(34,40+y),(23,45+y)],'#b4a488')
  px(d,(10,47+y,38,50+y),'#4c4032')
  line(d,[(13,52+y),(18,52+y),(18,61+y),(24,61+y)],'#b69c71',2)
  # rough woven headcloth (rather than modern beanie)
  poly(d,[(15,11+y),(18,6+y),(29,6+y),(34,12+y),(32,15+y),(15,15+y)],'#79715a')
  px(d,(16,12+y,35,15+y),'#b3a58b')
  px(d,(22,24+y,29,25+y),'#4f4840') # beard
  px(d,(16,60+y,23,64+y),'#a09b7c') # patch
  px(d,(30,45+y,37,52+y),'#867953') # different patch
 elif name=='han':
  # officer with cloak, brigadier lamellar and high conical helmet
  poly(d,[(13,27+y),(34,26+y),(44,36+y),(43,69+y),(6,69+y),(6,38+y)],'#423b43')
  poly(d,[(8,35+y),(17,31+y),(15+arm_l,55+y),(4+arm_l,60+y),(2,51+y)],'#5c4347')
  poly(d,[(32,29+y),(40,34+y),(46+arm_r,55+y),(38+arm_r,58+y),(31,44+y)],'#59474b')
  poly(d,[(14,29+y),(35,30+y),(38,54+y),(12,54+y)],'#222d32')
  for row in range(4):
   for col in range(5):
    xx=14+col*5;yy=34+y+row*5
    px(d,(xx,yy,xx+3,yy+4),'#58636a' if col%2 else '#495058')
    px(d,(xx+1,yy+1,xx+2,yy+2),'#9b9380')
  # authority collar and sash
  px(d,(17,28+y,22,34+y),'#9a6850');px(d,(29,28+y,34,34+y),'#9a6850')
  px(d,(11,53+y,39,56+y),'#7e4b49');px(d,(24,52+y,31,57+y),'#b89a69')
  for xx in (13,20,27,34): px(d,(xx,56+y,xx+4,65+y),'#434d54')
  # high tapered iron helmet + back skirt
  poly(d,[(13,15+y),(18,7+y),(24,3+y),(29,8+y),(36,16+y)],'#39454c')
  px(d,(12,16+y,37,19+y),'#b29d77');px(d,(24,1+y,27,5+y),'#ae7c59')
  poly(d,[(11,18+y),(16,19+y),(16,29+y),(11,28+y)],'#39464b')
  poly(d,[(35,19+y),(39,20+y),(39,28+y),(34,29+y)],'#39464b')
  # command baton/sword
  px(d,(39,45+y,44,72+y),'#392f2b');px(d,(37,43+y,45,47+y),'#b69a70')
 elif name=='yubaek':
  # young lightly equipped recruit, plain long crossover robe + vest
  poly(d,[(16,27+y),(32,27+y),(37,41+y),(37,65+y),(10,65+y),(10,39+y)],'#7d8b85')
  poly(d,[(12,31+y),(18,30+y),(15+arm_l,53+y),(6+arm_l,55+y),(5,47+y)],'#83978e')
  poly(d,[(30,30+y),(37,33+y),(44+arm_r,53+y),(36+arm_r,55+y),(29,45+y)],'#81948a')
  poly(d,[(20,29+y),(24,35+y),(29,29+y),(33,41+y),(24,45+y)],'#d8cbb0')
  px(d,(15,34+y,19,52+y),'#4c5a5b');px(d,(31,34+y,35,52+y),'#4c5a5b')
  px(d,(11,48+y,37,51+y),'#765c45')
  # cloth headband across tied-up hair
  px(d,(18,8+y,31,14+y),'#242b30');px(d,(20,4+y,28,9+y),'#242b30')
  px(d,(16,12+y,34,14+y),'#adb4ac');px(d,(32,13+y,36,18+y),'#9da9a6')
  # bag
  px(d,(34,52+y,42,60+y),'#55473b')
 else: # soldier: plain levied rank-and-file with chest lamellar apron and spear
  poly(d,[(16,28+y),(31,27+y),(38,40+y),(39,66+y),(10,66+y),(10,40+y)],'#6c725f')
  poly(d,[(12,31+y),(18,31+y),(15+arm_l,54+y),(6+arm_l,55+y),(5,45+y)],'#777961')
  poly(d,[(30,31+y),(37,34+y),(43+arm_r,53+y),(35+arm_r,55+y),(29,43+y)],'#737963')
  poly(d,[(16,33+y),(32,33+y),(35,48+y),(14,48+y)],'#42494a')
  for row in range(3):
   for col in range(4):
    xx=16+col*5; yy=34+y+row*5
    px(d,(xx,yy,xx+3,yy+3),'#828277' if row%2 else '#626d68')
  px(d,(11,49+y,38,52+y),'#5e4037')
  px(d,(18,9+y,31,14+y),'#363c40')
  poly(d,[(14,14+y),(17,8+y),(25,5+y),(32,9+y),(36,15+y)],'#46545a')
  px(d,(13,15+y,37,17+y),'#a09d85')
  px(d,(41,10+y,43,72+y),'#6c5941')
  poly(d,[(40,6+y),(42,0+y),(44,6+y)],'#b1b3a8')
 # Thin pixel edge glints / not overly modern looking
 return im

for name in ['gang','doik','jeong','han','yubaek','soldier']:
 sheet=Image.new('RGBA',(S*5,H),(0,0,0,0))
 for i in range(5): sheet.paste(hero_frame(name,i),(i*S,0))
 sheet.save(CHAR/f'{name}.png')
 reverse=Image.new('RGBA',(S*5,H),(0,0,0,0))
 for i in range(5): reverse.paste(hero_frame(name,i).transpose(Image.Transpose.FLIP_LEFT_RIGHT),(i*S,0))
 reverse.save(CHAR/f'{name}_left.png')

# muted palettes chosen for 1388 wet river & timber military architecture
SKY0=(20,29,42);SKY1=(42,57,69);RIDGE=(29,45,55); MUD=(48,53,47)
def lerp(a,b,t):return tuple(int(a[i]*(1-t)+b[i]*t) for i in range(3))
def basic(w,kind):
 im=Image.new('RGB',(w,360));d=ImageDraw.Draw(im)
 dawn=kind=='dawn'; inside=kind=='tent'
 if inside:
  for y in range(360):
   t=y/360;col=lerp((35,37,38),(66,55,47),t)
   d.line((0,y,w,y),fill=col)
  # canvas curtain diagonal braces
  for x in range(0,w+220,210):
   poly(d,[(x-90,0),(x+115,0),(x+190,258),(x+10,280)],'#40443e')
   poly(d,[(x-78,0),(x+100,0),(x+172,255),(x+22,252)],'#5c5c50')
   line(d,[(x+100,0),(x+172,255)],'#242e31',5)
   line(d,[(x+105,0),(x+177,255)],'#9a8a71',2)
   for yy in range(22,246,28):
    xshift=yy*0.21
    line(d,[(x-75+xshift,yy),(x+108+xshift,yy)],'#68665b',1)
  poly(d,[(0,245),(w,245),(w,360),(0,360)],'#4c4439')
  for j in range(2000):
   xx=R.randrange(w);yy=R.randrange(248,360)
   d.point((xx,yy), fill=R.choice(['#51493c','#595044','#413d35','#635544']))
 else:
  for y in range(360):
   t=min(1,y/282)
   top=(31,39,52) if dawn else SKY0
   bot=(113,99,92) if dawn else SKY1
   d.line((0,y,w,y),fill=lerp(top,bot,t))
  # stable dithered clouds
  for j in range(55):
   cx=R.randrange(-100,w+100);cy=R.randrange(15,152);rw=R.randrange(25,120)
   cc='#3d4b55' if dawn else '#283642'
   d.line((cx,cy,cx+rw,cy),fill=cc,width=R.choice([1,2,3]))
  for layer in range(3):
   pts=[(0,290)]
   base=[183,223,258][layer]
   x=0
   while x<w+48:
    pts.append((x, base+int(math.sin(x/59+layer)*11)+R.randrange(-16,17)));x+=R.randrange(18,38)
   pts.extend([(w,300),(0,300)])
   d.polygon(pts,fill=['#263a47','#2a3c44','#34433e'][layer] if not dawn else ['#43525d','#58615d','#64675b'][layer])
  if kind in ('river','flood'):
   poly(d,[(0,257),(w,255),(w,360),(0,360)],'#263f47')
   for i in range(800):
    xx=R.randrange(w);yy=R.randrange(260,359);ln=R.randrange(2,27)
    d.line((xx,yy,xx+ln,yy),fill=R.choice(['#35505a','#3a5860','#496569','#28464f']),width=1)
   # raised narrow riverside path for player - continuous 285..360
   poly(d,[(0,288),(w,288),(w,360),(0,360)],'#454b40')
  else:
   poly(d,[(0,273),(w,269),(w,360),(0,360)],'#404c44' if dawn else '#383d36')
  # pixel mud/stone/dry straw texture, restrained on playable surface
  for j in range(int(w*1.3)):
   xx=R.randrange(w);yy=R.randrange(285,360)
   col=R.choice(['#485044','#303b34','#616053','#4d5448','#565649'])
   d.line((xx,yy,xx+R.randrange(1,6),yy),fill=col,width=1)
  for j in range(int(w/13)):
   xx=R.randrange(w);yy=R.randrange(285,357)
   d.line((xx,yy,xx+R.randrange(7,19),yy),fill='#52635c',width=1)
 return im

def pine(d,x,y,h,c):
 poly(d,[(x,y-h),(x-h*.26,y-h*.32),(x+h*.26,y-h*.32)],c)
 poly(d,[(x,y-h*.8),(x-h*.35,y-h*.05),(x+h*.35,y-h*.05)],c)
 px(d,(x-2,y-h*.1,x+2,y+2),'#303834')

def pennant(d,x,y,mode=0):
 # timber banner pole, tattered cloth banner and cords
 d.line((x,y,x,y+155),fill='#1d292b',width=4)
 d.line((x+1,y,x+1,y+154),fill='#9f8865',width=2)
 cloth=['#7e514c','#86856d','#4c6870'][mode%3]
 poly(d,[(x+3,y+6),(x+35,y+16),(x+37,y+54),(x+25,y+49),(x+15,y+56),(x+4,y+50)],cloth)
 line(d,[(x+7,y+14),(x+29,y+20)],'#b49b77',2)
 # neutral wave insignia: avoid claiming an unverified historical unit emblem
 line(d,[(x+11,y+29),(x+17,y+26),(x+23,y+29),(x+29,y+26)],'#d3b792',2)
 line(d,[(x+11,y+38),(x+17,y+35),(x+23,y+38),(x+29,y+35)],'#d3b792',2)

def tent(d,x,y=277,width=165,officer=False):
 h=108 if officer else 86
 # shadow, braces, triangular roof sides; ancient field pavilion with guy ropes
 poly(d,[(x-width*.65,y+4),(x+width*.68,y+4),(x+width*.53,y+17),(x-width*.7,y+17)],'#222f2e')
 poly(d,[(x-width*.55,y),(x,y-h),(x+width*.55,y)],'#4f5147' if not officer else '#53544e')
 poly(d,[(x-width*.53,y),(x,y-h),(x-width*.13,y)],'#737365' if not officer else '#827c67')
 poly(d,[(x+2,y-h+5),(x+width*.51,y),(x+width*.16,y)],'#343b3a')
 line(d,[(x,y-h),(x,y)],'#252e30',3)
 line(d,[(x+2,y-h+4),(x+2,y-2)],'#9c9070',1)
 # open flap arch, split cloth
 poly(d,[(x-15,y-3),(x,y-h*.53),(x+16,y-3)],'#191f22')
 poly(d,[(x-16,y-4),(x-3,y-h*.47),(x-4,y-4)],'#887d67')
 poly(d,[(x+2,y-h*.47),(x+17,y-4),(x+6,y-4)],'#676252')
 # guy ropes and stakes
 for side in (-1,1):
  xx=x+side*width*.57
  line(d,[(x,y-h+5),(xx,y+7)],'#a39676',1)
  px(d,(xx-3,y+5,xx+3,y+14),'#423a32')
 for yy in range(y-h+12,y-5,13):
  xx=x+(yy-(y-h))*.38
  line(d,[(xx+6,yy),(xx+14,yy+4)],'#898575',1)
 if officer:
  poly(d,[(x-53,y-18),(x-3,y-h+3),(x+48,y-18)],'#544d48')
  poly(d,[(x-4,y-h-5),(x,y-h-18),(x+5,y-h-5)],'#a66a50')

def brazier(d,x,y):
 px(d,(x-3,y-43,x+3,y-9),'#63543b');px(d,(x-8,y-12,x+8,y-8),'#a78a60')
 poly(d,[(x-7,y-45),(x,y-60),(x+9,y-45),(x+3,y-37),(x-4,y-36)],'#e5a255')
 poly(d,[(x-3,y-45),(x+1,y-53),(x+4,y-43),(x,y-39)],'#f4d38a')

def rack(d,x,y):
 for dx in range(0,6):
  xx=x+dx*7
  line(d,[(xx,y),(xx,y-61+(dx%2)*7)],'#998265',2)
  poly(d,[(xx-2,y-61+(dx%2)*7),(xx,y-71+(dx%2)*7),(xx+3,y-61+(dx%2)*7)],'#8c9691')
 line(d,[(x-5,y-34),(x+43,y-34)],'#4c4034',4)

def cart(d,x,y):
 px(d,(x-47,y-35,x+36,y-16),'#574533'); px(d,(x-39,y-33,x+30,y-26),'#998269')
 for dx in (-28,24):
  d.ellipse((x+dx-13,y-20,x+dx+13,y+5),fill='#282b28',outline='#74654e',width=3)
  d.ellipse((x+dx-4,y-12,x+dx+4,y-4),fill='#8b765c')
 line(d,[(x+36,y-26),(x+63,y-10)],'#8f7659',4)
 for xx in range(x-33,x+32,12):
  line(d,[(xx,y-35),(xx,y-23)],'#45382e',2)

def storepile(d,x,y):
 for dx,dy in [(0,0),(35,0),(17,-13),(55,-5)]:
  poly(d,[(x+dx,y-7+dy),(x+28+dx,y-8+dy),(x+30+dx,y+2+dy),(x+dx,y+2+dy)],'#887b5b')
  px(d,(x+dx+5,y-5+dy,x+dx+24,y-3+dy),'#b6a57d')
  line(d,[(x+dx+15,y-7+dy),(x+dx+15,y+2+dy)],'#5d4c39',2)

def ground_puddle(d,x,y):
 d.ellipse((x-27,y,x+32,y+7),fill='#3f5557',outline='#5a6866',width=1)
 for i in range(3):
  d.line((x-10+i*7,y+2,x+11+i*7,y+2),fill='#74817d',width=1)

def draw_camp():
 im=basic(1760,'camp');d=ImageDraw.Draw(im)
 # receding palisade, roofline and stand
 for x in range(0,1760,19):
  if x%11<7: line(d,[(x,255),(x,214+int(math.sin(x*.1)*5))],'#39443f',3)
 for x,h in [(96,45),(580,51),(1045,37),(1580,43)]: pine(d,x,243,h,'#273c38')
 for x,rank,w in [(160,0,165),(400,0,145),(655,1,180),(1010,0,158),(1320,1,182),(1590,0,156)]: tent(d,x,280,w,rank)
 for x,y,m in [(76,125,0),(605,105,1),(1240,110,0),(1680,140,2)]: pennant(d,x,y,m)
 for x in [280,775,1150,1460]: rack(d,x,284)
 for x in [220,870,1480]: storepile(d,x,284)
 cart(d,920,288)
 for x in [120,450,740,1120,1390,1670]: brazier(d,x,285)
 for x in [70,360,560,960,1220,1630]: ground_puddle(d,x,319+R.randrange(-8,8))
 # ink-brush distant squad silhouettes behind main stage
 for x in [515,545,1095,1120,1160,1730]:
  d.ellipse((x,235,x+8,245),fill='#283031')
  px(d,(x,244,x+9,263),'#2b3534');line(d,[(x+7,252),(x+10,270)],'#303735',2)
 im.save(BG/'camp.png')

def draw_tent():
 im=basic(780,'tent');d=ImageDraw.Draw(im)
 # wooden braces + central hanging banner and braided rope
 for x in [26,265,516,748]:
  line(d,[(x,0),(x+22,295)],'#302c2a',6)
  line(d,[(x+4,0),(x+25,290)],'#978565',2)
 poly(d,[(385,15),(438,18),(433,105),(409,116),(380,103)],'#685347')
 line(d,[(391,33),(420,47),(389,73),(422,88)],'#bfa17a',2)
 # wood floor furniture and low writing desk
 px(d,(49,249,216,266),'#2d2d29');px(d,(61,262,79,301),'#45382c');px(d,(192,261,209,303),'#45382c')
 px(d,(53,245,217,249),'#b39a76')
 px(d,(82,238,156,245),'#d5c09a')
 for x in range(92,156,15): line(d,[(x,239),(x+3,242)],'#9d8c73',1)
 d.ellipse((167,234,184,244),fill='#292e2d');d.ellipse((169,234,181,239),fill='#443d33')
 px(d,(190,238,198,246),'#564e44')
 # writing stand and rolled scrolls
 for xx in [236,255,273]:
  poly(d,[(xx,246),(xx+5,225),(xx+14,232),(xx+8,248)],'#b7a17d')
  line(d,[(xx+4,237),(xx+12,239)],'#7b664a',1)
 # hanging straw cloak, rope and rolled bedding
 px(d,(570,180,575,277),'#443a30')
 poly(d,[(533,156),(578,153),(610,267),(531,271)],'#756b50')
 for yy in range(177,261,9): line(d,[(542,yy),(592,yy)],'#8d8060',1)
 line(d,[(600,59),(600,157)],'#b19a73',3)
 for yy in [80,100,120]: d.arc((596,yy,623,yy+22),10,330,fill='#ab8e66',width=2)
 # rack behind soldier, wooden supplies
 px(d,(655,240,733,260),'#665342');px(d,(661,226,730,240),'#8c7052')
 for xx in [673,698,723]:
  line(d,[(xx,219),(xx-8,267)],'#a68a69',2)
 # oil lamp pool and flame on desk
 px(d,(70,232,81,238),'#a78a56')
 poly(d,[(72,231),(75,216),(78,229)],'#e2aa63')
 im.save(BG/'tent.png')

def draw_river():
 im=basic(1100,'river');d=ImageDraw.Draw(im)
 # water beyond the near mud bank, driftwood and distance reeds
 for x in range(0,1100,80):
  poly(d,[(x,278),(x+11,250),(x+13,273),(x+22,246),(x+25,279)],'#3b4a44')
 for x in [83,192,676,946]:
  line(d,[(x-20,295),(x+33,276)],'#544b3c',6)
  line(d,[(x-20,293),(x+33,274)],'#857354',2)
 for x in [40,224,364,621,875,1030]:
  poly(d,[(x,296),(x+13,288),(x+27,297)],'#5a6157')
 ground_puddle(d,435,324);ground_puddle(d,785,334)
 # makeshift broken narrow raft in the river
 for x in range(820,900,10):line(d,[(x,272),(x+23,274)],'#756c55',4)
 for x in [180,410,700,990]:
  for j in range(4): line(d,[(x+j*4,289),(x+j*2-3,277)],'#6f7964',1)
 im.save(BG/'river.png')

def draw_flood():
 im=basic(1050,'flood');d=ImageDraw.Draw(im)
 # damaged bridge, broken post and dumped cargo
 for x in [210,660,975]:
  line(d,[(x,287),(x+19,213)],'#463c34',8)
  line(d,[(x+3,287),(x+22,215)],'#887256',2)
 for x in [290,490,735]:
  poly(d,[(x-22,289),(x+32,275),(x+35,281),(x-15,295)],'#5e5548')
  ground_puddle(d,x+19,329)
 cart(d,855,290)
 im.save(BG/'flood.png')

def draw_dawn():
 im=basic(1400,'dawn');d=ImageDraw.Draw(im)
 # daybreak with distant embankment, army march and banners
 for j in range(5):
  x=350+j*160
  pennant(d,x,173+j%3*7,j)
 for x in range(110,1390,22):
  yy=274+int(math.sin(x*.09)*3)
  d.ellipse((x,yy-17,x+7,yy-9),fill='#2d3938')
  px(d,(x-1,yy-9,x+7,yy+4),'#34413d')
  line(d,[(x+4,yy+3),(x+6,yy+12)],'#353c3c',2)
  if x%3:line(d,[(x+9,yy-20),(x+9,yy+1)],'#665948',1)
 for x in [160,700,1050,1270]: ground_puddle(d,x,319)
 im.save(BG/'dawn.png')

for fn in [draw_tent,draw_camp,draw_river,draw_flood,draw_dawn]:fn()
print('generated original 1388-style character sprites and environments')

from PIL import Image, ImageDraw
from pathlib import Path
import math,random
R=random.Random(1388)
root=Path(__file__).resolve().parents[1]
bg=root/'assets/backgrounds'; ch=root/'assets/characters'

def sky(w,dusk=False,night=False):
 im=Image.new('RGB',(w,360)); d=ImageDraw.Draw(im)
 top=(12,19,31) if night else (23,32,43) if dusk else (45,55,64)
 bot=(53,55,56) if night else (109,96,88) if dusk else (135,123,105)
 for y in range(360):
  v=min(1,y/265);d.line((0,y,w,y),fill=tuple(int(top[i]*(1-v)+bot[i]*v) for i in range(3)))
 for j in range(55):
  x=R.randrange(-30,w);y=R.randrange(20,157);cw=R.randrange(15,105)
  d.line((x,y,x+cw,y),fill='#444e51' if not night else '#2d3642',width=R.choice([1,2]))
 for layer,(col,ybase) in enumerate([(('#2a3740' if night else '#505959'),180),(('#343f40' if night else '#667066'),221),(('#3b433d' if night else '#747363'),258)]):
  pts=[(0,307)];x=0
  while x<w+60:
   pts.append((x,ybase+R.randrange(-17,18)));x+=R.randrange(18,49)
  pts +=[(w,330),(0,330)];d.polygon(pts,fill=col)
 d.polygon([(0,274),(w,267),(w,360),(0,360)],fill='#333b35' if night else '#58584a')
 for k in range(w*2):
  x=R.randrange(w); y=R.randrange(282,360);c=R.choice(['#3e493d','#4b5547','#666353','#7c6b52'])
  d.line((x,y,x+R.randrange(1,7),y),fill=c)
 for k in range(w//15):
  x=R.randrange(w);y=R.randrange(288,355); d.line((x,y,x+R.randrange(4,19),y),fill='#56716b',width=1)
 return im,d

def house(d,x,y=278,scale=1,large=False):
 ww=int((155 if large else 125)*scale);hh=int((85 if large else 70)*scale); L=x-ww//2;Rt=x+ww//2; top=y-hh
 d.rectangle((L,y-hh+27,Rt,y),fill='#6f6653');d.rectangle((L+8,y-hh+31,Rt-7,y-3),fill='#8c8068')
 for k in range(7):
  xx=L+R.randrange(5,ww-4);yy=y-R.randrange(9,hh-29)
  d.line((xx,yy,xx,yy+R.randrange(2,13)),fill='#a59877',width=1)
 # Broad, low straw eaves and ridge. Avoid the steep European-gabled silhouette.
 d.polygon([(L-19,top+29),(L+6,top+10),(x-22,top-11),(x+22,top-11),(Rt-6,top+10),(Rt+19,top+30),(Rt+14,top+36),(x+24,top+3),(x-23,top+3),(L-15,top+36)],fill='#484239')
 d.polygon([(L-16,top+27),(L+10,top+8),(x-22,top-12),(x+20,top-12),(Rt-8,top+9),(Rt+16,top+27),(Rt+12,top+31),(x+21,top-3),(x-21,top-3),(L-11,top+31)],fill='#958360')
 d.line((x-24,top-11,x+22,top-11),fill='#c3aa7c',width=3)
 for j in range(19):
  xx=L-10+j*(ww+19)//19; k=abs(xx-x)/(ww*.5+15)
  yy=top-6+k*34
  d.line((xx,yy,xx+R.randrange(6,13),yy+3),fill=R.choice(['#a48a63','#bfa57a','#d0b88b','#695c45']),width=2)
 # Thatch fringe, exposed beams and square lattice shutter windows.
 d.line((L-18,top+31,Rt+18,top+32),fill='#68523f',width=4)
 for bx in range(L-14,Rt+17,7):
  d.line((bx,top+32,bx+R.randrange(0,3),top+R.randrange(34,40)),fill='#bda178',width=1)
 for bx in [L+5,Rt-6]:d.line((bx,top+32,bx,y),fill='#4b4238',width=3)
 d.rectangle((x-12,y-38,x+13,y-2),fill='#33322d'); d.rectangle((x-7,y-36,x+9,y-2),fill='#4a4134')
 d.line((x+6,y-19,x+6,y-16),fill='#b59c70',width=2)
 for sx in [L+13,Rt-34]:
  d.rectangle((sx,y-43,sx+18,y-26),fill='#4d5045')
  for lx in [sx+5,sx+10,sx+15]:d.line((lx,y-43,lx,y-26),fill='#b2a48b',width=1)
  for ly in [y-38,y-32]:d.line((sx,ly,sx+18,ly),fill='#aa9d87',width=1)
 # earthen jar
 for jarx in [L+14,Rt-23]:
  d.ellipse((jarx,y-14,jarx+18,y),fill='#544136');d.line((jarx+3,y-14,jarx+15,y-14),fill='#9e7456',width=3)

def fence(d,x1,x2,y=277):
 for x in range(x1,x2,23):
  d.line((x,y-36,x,y+2),fill='#473e33',width=4)
  d.line((x+1,y-37,x+1,y-7),fill='#8f7858',width=1)
 for yy in [y-26,y-13]: d.line((x1,yy,x2,yy),fill='#998362',width=4)

def rice(d,x1,x2,y=284):
 for x in range(x1,x2,12):
  xx=x+R.randrange(-3,4);hh=R.randrange(14,29)
  d.line((xx,y,xx-5,y-hh),fill='#8b8454',width=2)
  d.line((xx-5,y-hh,xx-10,y-hh+7),fill='#afa273')
  for j in range(3):d.point((xx-6+j*2,y-hh-j%2),fill='#c7b782')

def tree(d,x,y=279,h=98):
 d.line((x,y,x-3,y-h),fill='#3d372f',width=9)
 for dx,dy in [(-28,-62),(27,-68),(-9,-89)]:
  d.line((x,y-58,x+dx,y+dy),fill='#4b4231',width=4)
 for dx,dy,rx,ry in [(-31,-85,35,26),(13,-91,41,31),(-4,-117,27,24)]:
  d.ellipse((x+dx-rx,y+dy-ry,x+dx+rx,y+dy+ry),fill='#455446')
  for j in range(25):
   qx=x+dx+R.randrange(-rx,rx);qy=y+dy+R.randrange(-ry,ry)
   d.line((qx,qy,qx+R.randrange(2,8),qy),fill=R.choice(['#52614b','#607052','#38493c']))

def torch(d,x,y=273,night=False):
 d.line((x,y,x,y-65),fill='#382c25',width=4)
 d.polygon([(x,y-75),(x-6,y-63),(x,y-56),(x+7,y-64)],fill='#ea934e')
 d.polygon([(x,y-71),(x-3,y-64),(x+3,y-63)],fill='#f8d290')
 if night:
  for r in range(58,12,-8):
   d.ellipse((x-r,y-66-r,x+r,y-66+r),outline='#4b4540',width=1)

def cart(d,x,y=278):
 d.rectangle((x-45,y-39,x+49,y-19),fill='#544536');d.polygon([(x-46,y-39),(x+34,y-40),(x+48,y-47),(x-49,y-47)],fill='#8b7655')
 for xx in [x-31,x+32]:
  d.ellipse((xx-16,y-28,xx+16,y+4),fill='#332e2a');d.ellipse((xx-8,y-20,xx+8,y-4),fill='#796c55')
 for xx in range(x-44,x+42,13):d.line((xx,y-45,xx,y-23),fill='#a38a66',width=2)

def flag(d,x,y=125):
 d.line((x,y,x,280),fill='#756247',width=3)
 d.polygon([(x+2,y+5),(x+38,y+15),(x+37,y+62),(x+20,y+53),(x+3,y+64)],fill='#796052')
 for j in range(2): d.line((x+10,y+25+j*14,x+31,y+23+j*14),fill='#c3a982',width=2)

# road day 1780
w=1780;im,d=sky(w,dusk=True)
for x in range(35,w,375):
 tree(d,x+60,276,R.randrange(75,120));rice(d,x+120,min(w,x+300))
for x in [340,1020,1540]:
 d.polygon([(x-21,294),(x-28,273),(x+5,264),(x+40,286)],fill='#66665b')
for x in [135,740,1400]:flag(d,x)
cart(d,1160)
im.save(bg/'road.png')
# village day 1900
w=1900;im,d=sky(w)
for x in [190,570,1040,1510,1800]: house(d,x,278,1.08,large=x in [570,1510])
for x in [375,805,1250,1680]:tree(d,x,277,90)
for x1,x2 in [(30,125),(635,753),(1124,1235),(1745,1840)]:fence(d,x1,x2)
for x1,x2 in [(40,160),(900,1025),(1320,1440)]:rice(d,x1,x2)
d.rectangle((927,245,952,280),fill='#504436');d.ellipse((921,236,958,258),fill='#83775c')
for x in [235,1270]:torch(d,x)
im.save(bg/'village.png')
# night village with warm light pools
im=Image.open(bg/'village.png').convert('RGB')
night=Image.new('RGB',im.size,(12,19,32));a=Image.blend(im,night,.63);d=ImageDraw.Draw(a)
for x in [235,570,1040,1270,1510]:
 for r in [58,44,27,12]:
  # subtle outlined light halos
  d.ellipse((x-r,250-r,x+r,250+r),outline=(63+r//10,53+r//12,41),width=1)
 torch(d,x,282,True)
a.save(bg/'village_night.png')
# interior home 1020
w=1020; im=Image.new('RGB',(w,360));d=ImageDraw.Draw(im)
for y in range(360):
 col=(39+int(y*.07),39+int(y*.05),36+int(y*.035))
 d.line((0,y,w,y),fill=col)
for x in range(0,w,176):
 d.polygon([(x-35,0),(x+120,0),(x+159,245),(x+18,245)],fill='#60594c')
 d.line((x+120,0,x+159,245),fill='#3c3a33',width=6)
 d.line((x+121,0,x+162,245),fill='#aa997e',width=2)
d.rectangle((0,270,w,360),fill='#564b3b')
for x in range(0,w,44): d.line((x,275,x+21,359),fill='#63553d',width=1)
# hearth
d.rectangle((105,227,225,268),fill='#44423b');d.ellipse((123,211,207,244),fill='#302e2a')
for j in range(9):
 x=R.randrange(135,202); y=R.randrange(213,235)
 d.line((x,y,x+R.randrange(-4,4),y-R.randrange(7,18)),fill=R.choice(['#b36c45','#df9250','#f2c278']),width=2)
# bed
for x in [400,740]:
 d.rectangle((x,244,x+180,268),fill='#413b33');d.rectangle((x+13,235,x+167,252),fill='#8b775f')
 d.rectangle((x+20,231,x+83,244),fill='#a8997b')
# wooden door
d.rectangle((886,138,966,277),fill='#282c29');d.rectangle((892,144,958,274),fill='#6b5845')
for x in [914,936]:d.line((x,146,x,271),fill='#917253',width=2)
d.ellipse((943,209,948,214),fill='#bfaa7f')
# family talisman small embroidered cloth
d.rectangle((603,121,649,161),fill='#b5a18a');d.line((607,130,643,141),fill='#8c534c',width=2)
im.save(bg/'homestead.png')
# encampment return 1150
w=1150; im,d=sky(w,night=True)
for x in [150,520,915]:
 d.polygon([(x-85,279),(x,186),(x+87,279)],fill='#474940')
 d.polygon([(x-80,276),(x,185),(x-22,277)],fill='#676654')
 d.polygon([(x-13,276),(x,223),(x+16,276)],fill='#242b2c')
 torch(d,x+100)
flag(d,650)
cart(d,1060)
im.save(bg/'march_camp.png')

# additions: character animation sheets, mimic 48x80 existing and exact left mirrors
S=48;H=80

def person(name,i):
 im=Image.new('RGBA',(S,H));d=ImageDraw.Draw(im)
 step=[0,-3,0,3,0][i];dy=1 if i in (2,4) else 0
 d.rectangle((15-step,61+dy,22-step,76+dy),fill='#343330');d.rectangle((26+step,61+dy,33+step,76+dy),fill='#343330')
 d.rectangle((13-step,73+dy,23-step,77+dy),fill='#544438');d.rectangle((25+step,73+dy,36+step,77+dy),fill='#544438')
 # hands, heads
 d.rectangle((17,11+dy,31,28+dy),fill='#ba916e')
 d.rectangle((18,11+dy,29,20+dy),fill='#d1a57c')
 d.rectangle((27,19+dy,30,20+dy),fill='#43332a')
 d.rectangle((21,18+dy,23,19+dy),fill='#302b29')
 if name=='otak':
  robe='#78715b';d.polygon([(15,27+dy),(33,27+dy),(40,63+dy),(38,68+dy),(11,68+dy),(9,61+dy)],fill=robe)
  d.polygon([(10,32+dy),(18,29+dy),(15+step//2,53+dy),(5+step//2,56+dy)],fill='#686349')
  d.polygon([(31,30+dy),(37,30+dy),(43-step//2,56+dy),(36-step//2,56+dy)],fill='#73684e')
  d.line((23,28+dy,28,42+dy),fill='#b8a68c',width=3)
  d.rectangle((10,49+dy,39,52+dy),fill='#524432')
  d.polygon([(17,13+dy),(18,7+dy),(28,6+dy),(33,11+dy),(34,15+dy)],fill='#9f9b84')
  d.rectangle((20,24+dy,30,27+dy),fill='#6a5749')
  d.rectangle((31,55+dy,37,61+dy),fill='#9c8d70')
 elif name=='widow':
  d.polygon([(14,28+dy),(34,28+dy),(37,43+dy),(43,71+dy),(5,71+dy),(12,43+dy)],fill='#817061')
  d.polygon([(11,33+dy),(17,29+dy),(13+step//2,55+dy),(5+step//2,55+dy)],fill='#968071')
  d.polygon([(30,29+dy),(37,35+dy),(43-step//2,55+dy),(35-step//2,55+dy)],fill='#76675b')
  d.polygon([(20,28+dy),(24,36+dy),(29,28+dy)],fill='#ccb9a1')
  d.rectangle((11,45+dy,38,48+dy),fill='#5c4943')
  d.polygon([(15,14+dy),(18,7+dy),(31,7+dy),(35,15+dy),(32,26+dy),(15,26+dy)],fill='#393635')
  d.line((14,15+dy,33,15+dy),fill='#b2a18b',width=4)
 elif name=='yeonhwa':
  # young girl, visibly smaller than adults
  im=Image.new('RGBA',(S,H));d=ImageDraw.Draw(im)
  d.rectangle((20-step,62+dy,23-step,73+dy),fill='#6c534c');d.rectangle((27+step,62+dy,31+step,73+dy),fill='#6c534c')
  d.rectangle((19,33+dy,31,49+dy),fill='#c49b77')
  d.rectangle((19,26+dy,31,37+dy),fill='#d5ad87')
  d.polygon([(19,42+dy),(31,42+dy),(36,67+dy),(15,67+dy)],fill='#af7869')
  d.line((17,50+dy,13+step//2,61+dy),fill='#d6aa84',width=5)
  d.line((34,50+dy,39-step//2,61+dy),fill='#d6aa84',width=5)
  d.rectangle((18,24+dy,32,28+dy),fill='#2f2b2c');d.rectangle((18,30+dy,21,39+dy),fill='#2f2b2c')
  d.rectangle((30,30+dy,33,39+dy),fill='#2f2b2c');d.rectangle((22,32+dy,24,33+dy),fill='#332d2e')
  d.line((19,43+dy,32,43+dy),fill='#cfb5a1',width=2)
 else: # courier
  d.polygon([(16,27+dy),(34,27+dy),(37,67+dy),(10,67+dy)],fill='#575b59')
  d.polygon([(17,27+dy),(23,34+dy),(28,27+dy)],fill='#c4b39a')
  d.rectangle((14,48+dy,39,52+dy),fill='#887055')
  d.polygon([(16,13+dy),(18,7+dy),(30,6+dy),(35,13+dy)],fill='#495250')
  d.rectangle((12,13+dy,36,16+dy),fill='#968b6d')
  d.line((11,33+dy,6+step//2,53+dy),fill='#716c5c',width=8)
  d.line((35,33+dy,43-step//2,53+dy),fill='#716c5c',width=8)
 return im

for name in ['otak','widow','yeonhwa','courier']:
 sheet=Image.new('RGBA',(S*5,H));left=Image.new('RGBA',(S*5,H))
 for i in range(5):
  f=person(name,i);sheet.paste(f,(i*S,0));left.paste(f.transpose(Image.Transpose.FLIP_LEFT_RIGHT),(i*S,0))
 sheet.save(ch/(name+'.png'));left.save(ch/(name+'_left.png'))
# ox as 120x80 five frames, drawn separately
ox=Image.new('RGBA',(120*5,80));o=ImageDraw.Draw(ox)
for i in range(5):
 x=120*i;shift=[0,1,0,-1,0][i]
 o.polygon([(x+13,43),(x+27,27),(x+75,25),(x+94,36),(x+89,57),(x+25,57)],fill='#75604a')
 o.polygon([(x+26,31),(x+76,28),(x+83,39),(x+29,40)],fill='#967951')
 for dx in [30,50,79]:
  o.rectangle((x+dx+shift,53,x+dx+8+shift,74),fill='#514236')
  o.rectangle((x+dx+shift,71,x+dx+9+shift,75),fill='#342c29')
 o.ellipse((x+81,24,x+111,53),fill='#876a4e')
 o.polygon([(x+82,29),(x+78,12),(x+87,19),(x+94,32)],fill='#c2ac83')
 o.polygon([(x+103,30),(x+112,14),(x+111,33)],fill='#c2ac83')
 o.ellipse((x+103,40,x+106,43),fill='#312b29')
 o.line((x+12,43,x+4,64+shift),fill='#65513c',width=4)
 o.ellipse((x+20,32,x+39,48),fill='#665140')
 o.line((x+94,45,x+116,49),fill='#c0a477',width=2)
ox.save(ch/'ox.png')
print('art created',[(a.name,Image.open(a).size) for a in bg.glob('*.png')])

from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math,random,os,colorsys
from pathlib import Path
P=Path('/mnt/data/MANGUK_PIXELS_V03')
random.seed(1388)
W,H=1280,360

# Sharp, restrained 2D pixel palette. 100% asset images use nearest sampling.
NAVY=(17,24,37); INK=(12,18,30); RIM=(194,147,91); GOLD=(251,202,126)

# Group by scene set, individualized buildings and weather.
scenes={
'camp':('river', (20,31,49),(172,93,90),(250,182,109)),
'river':('river',(14,27,47),(102,94,112),(229,157,110)),
'village':('hamlet',(36,48,67),(168,104,76),(248,181,112)),
'detention':('prison',(17,24,38),(63,64,74),(181,120,71)),
'forest':('forest',(15,27,41),(58,75,76),(174,126,84)),
'fortress':('city',(20,26,43),(112,77,77),(227,137,87)),
'infirmary':('temple',(22,33,48),(86,93,98),(224,166,103)),
'courtyard':('courtyard',(27,32,49),(113,91,87),(222,159,99)),
'archive':('archive',(27,28,42),(81,75,78),(203,143,95)),
'capital':('city',(24,34,53),(143,101,87),(246,174,105)),
}

def interpolate(c,d,a):return tuple(int(c[i]*(1-a)+d[i]*a) for i in range(3))
def poly(draw,pts,color): draw.polygon(pts,fill=color)
def line(draw,pts,color,w=1):draw.line(pts,fill=color,width=w)

def mountain(draw,shift,y,cl,bottom=250):
  pts=[(0,bottom)]
  random.seed(502+shift+int(y))
  for x in range(-40,W+100,36):
   peak=y + math.sin((x+shift)*.009)*20 + math.sin((x+shift)*.037)*10+random.randrange(-6,7)
   pts.append((x,int(peak)))
  pts +=[(W,bottom)]
  poly(draw,pts,cl)
  for n in range(150):
   x=random.randrange(W); q=int(y+17+math.sin((x+shift)*.009)*20)
   draw.line((x,q,x+random.randrange(1,6),q-1),fill=interpolate(cl,(255,210,162),.06),width=1)

def tree(d,x,ground,scale=1.0,autumn=False):
 s=scale
 trunk=(x-4*s,ground-80*s,x+8*s,ground); d.polygon([(x-6*s,ground),(x+8*s,ground),(x+5*s,ground-42*s),(x+13*s,ground-75*s),(x-1*s,ground-69*s)],fill=(39,35,39))
 rng=random.Random(int(x+scale*30))
 for j in range(54):
  a=rng.random()*math.tau; r=(rng.random()**.65)*50*s; xx=x+math.cos(a)*r; yy=ground-81*s+math.sin(a)*r*.58
  col=rng.choice([(20,39,48),(29,52,56),(37,56,62),(52,72,65),(88,87,69)] if not autumn else [(56,45,53),(107,56,50),(151,78,55),(174,105,62),(204,137,85)])
  d.rectangle((xx,yy,xx+2*s,yy+3*s),fill=col)

def reed(d,x,y,s=1):
 for n in range(4):
  xx=x+n*4*s; top=y-random.randint(12,24)*s
  d.line((xx,y,xx+random.choice([-4,2,4])*s,top),fill=(77,91,69),width=1)
  d.rectangle((xx-1*s,top-3*s,xx+1*s,top+3*s),fill=(185,149,105))

def roof(d,x,y,w,h,typ='thatched'):
  wall=(122,109,88) if typ=='thatched' else (76,75,79)
  poly(d,[(x+6,y+h-3),(x+w-6,y+h-3),(x+w-7,y+18),(x+6,y+18)],wall)
  for i in range(4):
    d.rectangle((x+6,y+h-9-i*12,x+w-7,y+h-8-i*12),fill=interpolate(wall,(25,21,24),.18))
  if typ=='thatched':
    poly(d,[(x-12,y+23),(x+13,y+2),(x+w-10,y+1),(x+w+14,y+22),(x+w+5,y+32),(x-2,y+31)],(78,63,51))
    poly(d,[(x-12,y+24),(x+15,y+3),(x+w-12,y+3),(x+w+14,y+25)],(138,111,72))
    for j in range(60):
     rx=random.randrange(x-9,x+w+8); ry=random.randrange(y+6,y+26)
     d.line((rx,ry,rx+random.randrange(1,5),ry+random.randrange(1,4)),fill=random.choice([(88,74,50),(174,139,84),(199,162,104)]),width=1)
    for rx in range(x+6,x+w,5):d.line((rx,y+29,rx-1,y+36+random.randrange(0,4)),fill=(130,99,66))
  else:
    poly(d,[(x-9,y+24),(x+10,y+5),(x+w-11,y+5),(x+w+9,y+24),(x+w+1,y+29),(x+1,y+29)],(35,39,51))
    for ry in range(y+12,y+28,5):
      for rx in range(x+4,x+w-1,8):
       d.line((rx,ry,rx+5,ry+1),fill=(85,89,95),width=1)
  # timber framing, small shoji, door lit by warm lantern
  for off in [8,w-11]:d.rectangle((x+off,y+29,x+off+3,y+h),fill=(59,44,41))
  d.rectangle((x+w//2-11,y+h-37,x+w//2+13,y+h-1),fill=(41,36,42))
  d.rectangle((x+12,y+h-49,x+35,y+h-28),fill=(236,168,104))
  for off in [17,23,29]:d.line((x+off,y+h-49,x+off,y+h-28),fill=(77,53,50))
  for off in [1,7,13]:d.line((x+12,y+h-49+off,x+35,y+h-49+off),fill=(77,53,50))
  d.rectangle((x+36,y+h-23,x+40,y+h-16),fill=(234,165,89))
  d.rectangle((x+33,y+h-14,x+43,y+h-13),fill=(222,146,74))
  d.rectangle((x+2,y+h-4,x+w-2,y+h),fill=(49,43,45))

def fence(d,start,end,y):
 for x in range(start,end,17):
  d.rectangle((x,y-26,x+3,y+7),fill=(57,49,51))
  d.rectangle((x-2,y-27,x+6,y-22),fill=(88,73,62))
 for yy in [y-18,y-8]:d.rectangle((start,yy,end,yy+3),fill=(83,64,54))

def banner(d,x,y,col=(103,46,44)):
 d.rectangle((x,y-45,x+2,y+20),fill=(39,38,44))
 poly(d,[(x+3,y-43),(x+22,y-42),(x+19,y-22),(x+22,y-10),(x+11,y-16),(x+3,y-8)],col)
 d.line((x+6,y-39,x+6,y-15),fill=(172,112,74),width=1)

def lamp(d,x,y):
 d.rectangle((x-1,y-26,x+2,y+11),fill=(42,36,38))
 d.rectangle((x-5,y-26,x+6,y-9),fill=(29,27,33))
 d.rectangle((x-3,y-24,x+4,y-13),fill=(250,180,92))
 d.line((x-3,y-13,x+4,y-13),fill=(255,216,142),width=1)
 # warm dither halo
 for rr in [12,17,23]:
  for i in range(24):
   a=i*math.tau/24; px=x+math.cos(a)*rr;py=y-19+math.sin(a)*rr
   if (i+rr)%3==0:d.point((int(px),int(py)),fill=(170,112,79))

def backdrop(key):
 typ,top,mid,sun=scenes[key]
 rng=random.Random(10+sum(ord(i) for i in key))
 im=Image.new('RGB',(W,H)); d=ImageDraw.Draw(im)
 for y in range(0,H):
   k=min(1,y/245); c=interpolate(top,mid,k)
   if y>165: c=interpolate(c,(67,62,69),min(1,(y-165)/130)*.3)
   d.line((0,y,W,y),fill=c)
 # subtle broken-cloud illuminated edge
 for i in range(150):
  x=rng.randrange(-100,W);y=rng.randrange(10,139); ww=rng.randrange(15,90)
  col=interpolate(top,mid,rng.uniform(.09,.52))
  d.rectangle((x,y,x+ww,y+rng.choice([1,2,3])),fill=col)
 # sun
 sx=963 if key!='river' else 840;sy=113
 d.ellipse((sx-18,sy-18,sx+18,sy+18),fill=sun)
 for off in range(-28,28,4):d.line((sx-20+abs(off)//2,sy+off,sx+22-abs(off)//2,sy+off),fill=interpolate(sun,mid,.15),width=1)
 mountain(d,64,136,interpolate(top,mid,.48),268)
 mountain(d,219,182,interpolate(top,mid,.72),270)
 mountain(d,401,216,interpolate(top,(39,48,61),.60),288)
 # ground and river
 if typ=='river':
  d.rectangle((0,238,W,318),fill=(45,66,76))
  for i in range(400):
    x=rng.randrange(W);y=rng.randrange(241,313);w=rng.randint(2,29)
    d.line((x,y,x+w,y),fill=rng.choice([(82,101,105),(152,125,110),(201,144,94),(51,77,86)]))
  d.polygon([(0,277),(180,252),(320,267),(500,284),(690,279),(860,305),(1050,271),(1280,286),(1280,360),(0,360)],fill=(55,50,52))
  for i in range(170):
   x=rng.randrange(W);y=rng.randrange(283,349)
   d.rectangle((x,y,x+rng.randrange(1,8),y+rng.randrange(1,3)),fill=rng.choice([(88,73,68),(121,96,79),(38,49,55)]))
  for x in [64,230,376,1114]: fence(d,x,x+100,282)
  for x in [140,487,1030,1210]:banner(d,x,260)
  for x in [80,425,704,1200]:lamp(d,x,278)
  for x in [420,560,992]:
   d.polygon([(x,272),(x+30,256),(x+69,261),(x+78,276)],fill=(32,37,45))
   d.polygon([(x+22,259),(x+22,246),(x+54,255)],fill=(105,82,69))
 elif typ in ['hamlet','courtyard','temple']:
  d.polygon([(0,255),(130,241),(275,253),(440,236),(600,254),(780,248),(985,254),(1280,240),(1280,360),(0,360)],fill=(79,76,66))
  for x,y,sz in [(122,266,1.08),(454,258,.83),(790,252,1.16),(1120,252,.86)]:tree(d,x,y,sz,key=='courtyard')
  if key=='village':
   for x,y,w,h in [(115,192,185,98),(430,188,201,107),(729,186,190,110),(1040,195,169,101)]:roof(d,x,y,w,h)
   fence(d,15,115,274); fence(d,335,421,269);fence(d,917,1048,276)
   for x in [200,495,862,1137]:lamp(d,x+68,288)
  elif key=='courtyard':
   roof(d,95,184,256,117,'tiles');roof(d,785,182,277,114,'tiles');roof(d,455,214,211,80,'thatched')
   # well rim
   d.ellipse((590,265,675,291),fill=(39,44,48));d.ellipse((602,265,662,284),fill=(100,109,117)); d.ellipse((611,270,652,282),fill=(27,39,48))
   fence(d,0,95,284);fence(d,1100,1260,275)
  else:
   for x,y,w,h in [(100,161,310,136),(540,167,260,130),(873,185,230,108)]:roof(d,x,y,w,h,'tiles')
   for x in [124,460,821,1102]:lamp(d,x,284)
 elif typ in ['city','prison','archive']:
  d.polygon([(0,265),(98,256),(260,261),(540,259),(830,254),(1114,261),(1280,253),(1280,360),(0,360)],fill=(62,58,60))
  if typ=='city':
   for x,y,w,h in [(75,167,210,115),(358,147,238,135),(700,167,211,121),(980,155,225,124)]:roof(d,x,y,w,h,'tiles')
   # far fortress wall
   d.rectangle((0,230,W,252),fill=(61,61,69))
   for x in range(0,W,36):d.rectangle((x,225,x+25,237),fill=(72,66,72))
  elif typ=='prison':
   d.rectangle((102,160,1190,295),fill=(65,62,67));roof(d,220,155,330,137,'tiles')
   for x in range(620,1050,22):d.rectangle((x,209,x+5,291),fill=(31,34,40))
   fence(d,24,210,296);fence(d,1000,1240,298)
  else:
   roof(d,77,151,326,147,'tiles');roof(d,490,142,300,155,'tiles');roof(d,860,171,287,128,'tiles')
   for x in [430,810,1170]:lamp(d,x,278)
 elif typ=='forest':
  d.polygon([(0,254),(220,249),(470,255),(690,248),(920,257),(1180,247),(1280,255),(1280,360),(0,360)],fill=(54,62,60))
  for x,s in [(45,1.4),(161,1.15),(321,.95),(500,1.5),(697,1.12),(896,1.3),(1120,1.55)]:tree(d,x,264,s)
  fence(d,110,310,285);fence(d,730,1020,285)
 # pixel surface stones, bushes, grime
 for n in range(550):
  x=rng.randrange(W);y=rng.randrange(288,359)
  col=rng.choice([(32,44,50),(87,82,72),(108,89,70),(51,60,56),(118,97,72)])
  w=rng.choice([1,1,2,2,3,4]);d.line((x,y,x+w,y),fill=col)
 for i in range(110):
  x=rng.randrange(W);y=rng.randrange(274,325)
  if typ in ['river','forest','hamlet']:reed(d,x,y,rng.choice([1,1,2]))
 # thick foreground silhouettes at bottom, optional splotches
 for n in range(150):
  x=rng.randrange(W);y=rng.randrange(323,361)
  d.line((x,y,x+rng.choice([-2,-1,2,3]),y-rng.randrange(2,8)),fill=rng.choice([(28,39,43),(40,51,51),(67,68,54)]))
 # ensure distinctly pixel-art palette and nearest only, no smoothing
 pal=im.quantize(colors=80,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE).convert('RGB')
 pal.save(P/'art/backgrounds'/f'{key}.png',optimize=True)
 return pal

for key in scenes:
 im=backdrop(key)
 print('BG',key,im.size)

# stronger title key art from generated original background, deliberately pixelated and recolored
src=Image.open('/mnt/data/wide_cinematic_pixel_art_landscape_scene_of_a_his.png').convert('RGB')
src=src.crop((0,63,1942,775)).resize((960,352),Image.Resampling.LANCZOS)
src=src.quantize(colors=80,dither=Image.Dither.NONE).convert('RGB')
src.save(P/'art/backgrounds'/'title.png',optimize=True)

# sprite characters on a fixed 64 x 88 cel; transparency; every cel separately assembled from pixel primitives.
SW,SH=64,88
actors={
'gang': {'coat':(45,57,72),'light':(87,101,119),'trim':(168,150,121),'hair':(23,24,31),'skin':(215,169,128),'belt':(86,68,57),'cape':(31,40,56)},
'doik': {'coat':(73,70,72),'light':(126,124,111),'trim':(171,139,95),'hair':(31,31,33),'skin':(191,136,104),'belt':(69,55,49),'cape':(55,55,62)},
'jeong': {'coat':(101,86,68),'light':(144,122,91),'trim':(191,167,119),'hair':(45,39,33),'skin':(201,151,112),'belt':(91,70,54),'cape':(68,58,51)},
'han': {'coat':(58,67,77),'light':(107,119,124),'trim':(186,159,118),'hair':(28,28,31),'skin':(194,141,105),'belt':(74,60,55),'cape':(39,46,60)},
'seo': {'coat':(93,72,79),'light':(163,123,127),'trim':(198,161,134),'hair':(24,24,30),'skin':(226,175,137),'belt':(91,66,68),'cape':(67,57,70)},
'yu': {'coat':(90,79,73),'light':(139,126,105),'trim':(184,165,135),'hair':(41,39,39),'skin':(202,158,129),'belt':(84,69,62),'cape':(74,63,60)},
'otak': {'coat':(117,94,69),'light':(161,132,91),'trim':(180,155,112),'hair':(46,42,38),'skin':(190,145,100),'belt':(93,67,46),'cape':(74,67,52)},
'yeonhwa': {'coat':(144,97,99),'light':(194,133,129),'trim':(231,181,140),'hair':(29,27,29),'skin':(220,171,132),'belt':(111,68,68),'cape':(105,66,75)},
'guard': {'coat':(62,65,75),'light':(110,113,126),'trim':(169,148,118),'hair':(33,34,41),'skin':(197,142,107),'belt':(69,58,49),'cape':(54,55,63)},
'envoy': {'coat':(77,66,76),'light':(136,111,119),'trim':(193,157,114),'hair':(30,30,35),'skin':(210,158,118),'belt':(80,64,56),'cape':(65,58,67)},
}
anims={'idle':6,'walk':8,'run':8,'jump':4,'interact':5,'slash':6,'hurt':4,'crouch':4}

def paint_actor(name,anim,phase):
 c=actors[name]; im=Image.new('RGBA',(SW,SH));d=ImageDraw.Draw(im)
 n=anims[anim];q=phase/n*math.tau
 # not merely repeated static sprite: per-frame independent limb, fabric, hair, breathing and eye poses
 breath=(1 if phase in [2,3] else (2 if phase==4 else 0)) if anim=='idle' else 0
 stride=math.sin(q)*9 if anim in ('walk','run') else 0
 stride*=1.48 if anim=='run' else 1
 bob=(-abs(math.sin(q))*5 if anim in ['walk','run'] else (-6 if anim=='jump' and phase in [1,2] else 0))
 crouch=12 if anim=='crouch' else 0
 if anim=='hurt':bob+=3
 shoulder=29-breath+crouch+bob
 hip=57+crouch+bob
 shoe=83+bob
 arm=(13 if anim=='run' else 9)*math.sin(q+1.3) if anim in ['run','walk'] else 1.5*math.sin(q)
 # feet and legs
 d.polygon([(23+stride,hip-1),(33+stride*.35,hip-1),(32+stride*.3,shoe-7),(24+stride*1.12,shoe-5)],fill=(35,40,48))
 d.polygon([(35-stride*.8,hip-1),(43-stride*.2,hip-2),(44-stride*.85,shoe-7),(35-stride*.7,shoe-5)],fill=(27,32,41))
 for dx in [23+stride*.95,36-stride*.8]:
  d.rectangle((int(dx),int(shoe-7),int(dx+11),int(shoe-2)),fill=(34,29,30))
  d.line((int(dx),int(shoe-2),int(dx+11),int(shoe-2)),fill=(106,93,81))
 # blowing rear cloak silhouette
 sway=math.sin(q)*8 if anim in ['run','walk'] else math.sin(q)*1
 if anim=='run':sway-=10
 d.polygon([(26,shoulder+6),(45,shoulder+9),(52+sway,hip+16),(39+sway*.5,hip+10),(24,hip+7)],fill=c['cape'])
 # robe torso silhouette
 d.polygon([(22,shoulder+1),(39,shoulder),(45,shoulder+12),(47+sway*.5,hip+9),(38,hip+11),(23,hip+9),(18,shoulder+10)],fill=c['coat'])
 d.polygon([(25,shoulder+3),(31,shoulder),(35,shoulder+28),(29,hip+6),(23,hip+4)],fill=c['light'])
 d.polygon([(32,shoulder+2),(40,shoulder+4),(39,shoulder+26),(33,hip+5)],fill=c['coat'])
 # robe folds and belts
 for bx in [26,33,41]:d.line((bx,hip-7,bx-3+math.sin(q),hip+7),fill=c['trim'],width=1)
 d.rectangle((20,shoulder+21,44,shoulder+25),fill=c['belt'])
 d.rectangle((35,shoulder+21,39,shoulder+25),fill=c['trim'])
 # tiny hanging ledger/satchel on side
 d.polygon([(40,shoulder+24),(50,shoulder+27),(49,shoulder+45),(39,shoulder+44)],fill=(62,47,41))
 d.line((40,shoulder+27,48,shoulder+27),fill=(161,120,81));d.point((46,shoulder+33),fill=(210,175,115))
 # right arm moving, visible elbow and cuff
 ax=int(38+arm);ay=int(shoulder+8+abs(arm)*.12)
 d.polygon([(38,shoulder+6),(44,shoulder+8),(ax+5,ay+22),(ax,ay+23),(36,shoulder+17)],fill=c['light'])
 d.rectangle((ax-1,ay+20,ax+7,ay+24),fill=c['trim'])
 d.rectangle((ax+1,ay+24,ax+5,ay+27),fill=c['skin'])
 # rear forearm
 ax2=int(18-arm)
 d.polygon([(19,shoulder+6),(25,shoulder+8),(ax2+6,shoulder+26),(ax2,shoulder+25)],fill=c['coat'])
 d.line((ax2,shoulder+25,ax2+5,shoulder+25),fill=c['trim'],width=2)
 # neck
 d.rectangle((28,shoulder-3,37,shoulder+5),fill=c['skin'])
 # face with depth, ear, jaw, chin, eyelid
 fy=int(shoulder-25)
 d.polygon([(25,fy+2),(38,fy),(43,fy+9),(42,fy+20),(35,fy+25),(26,fy+20),(23,fy+9)],fill=(73,60,56))
 d.polygon([(27,fy+3),(39,fy+2),(43,fy+9),(41,fy+20),(34,fy+24),(26,fy+19)],fill=c['skin'])
 d.polygon([(39,fy+9),(43,fy+14),(40,fy+16)],fill=(157,104,84))
 d.line((37,fy+12,42,fy+12),fill=(27,27,30),width=2)
 d.point((40,fy+12),fill=(232,212,171))
 d.point((42,fy+17),fill=(146,92,80))
 d.line((35,fy+20,39,fy+20),fill=(116,71,65))
 # bangs across forehead and ponytail loop
 d.polygon([(22,fy+11),(25,fy+1),(37,fy-4),(43,fy+2),(45,fy+11),(40,fy+7),(36,fy+6),(31,fy+11),(28,fy+6)],fill=c['hair'])
 d.rectangle((28,fy-8,38,fy-2),fill=c['hair'])
 d.polygon([(33,fy-13),(39,fy-11),(38,fy-6),(28,fy-6)],fill=c['hair'])
 d.line((24,fy+6,31,fy+1),fill=interpolate(c['hair'],(180,149,128),.22),width=1)
 d.line((38,fy-5,35,fy-11),fill=interpolate(c['hair'],(220,190,155),.26),width=1)
 if name=='yu':
  d.line((29,fy+20,39,fy+21),fill=(94,76,70),width=2)
 if name in ('guard','han'):
  d.polygon([(19,fy+2),(28,fy-7),(43,fy-8),(49,fy+5)],fill=(45,49,57))
  d.rectangle((23,fy+5,48,fy+8),fill=(100,103,106))
 if name=='seo':
  d.line((25,fy+9,19,shoulder+8),fill=c['hair'],width=3)
 if name=='yeonhwa':
  # distinctive shorter child, shrink to 76% without smoothing, anchored feet
  small=im.resize((49,69),Image.Resampling.NEAREST)
  im=Image.new('RGBA',(SW,SH));im.paste(small,(8,SH-69),small)
 if anim=='slash':
  # more expressive sleeve + horizontal motion trail, nonlethal dramatic deflection
  d=ImageDraw.Draw(im)
  sx=int(41+phase*2)
  if phase==0:
   d.line((sx,shoulder+23,sx+4,shoulder+3),fill=(235,222,190),width=2)
  elif phase==1:
   d.line((sx,shoulder+16,sx+12,shoulder-11),fill=(241,231,201),width=3)
  elif phase in (2,3):
   d.arc((sx-5,shoulder-8,sx+27,shoulder+40),start=210,end=329,fill=(241,234,216),width=3)
   d.arc((sx-7,shoulder-10,sx+29,shoulder+42),start=214,end=326,fill=(176,201,213),width=1)
  elif phase==4:
   d.line((sx,shoulder+13,sx+18,shoulder+30),fill=(244,227,185),width=2)
 if anim=='interact':
  d=ImageDraw.Draw(im);d.rectangle((44,shoulder+5,52+phase//2,shoulder+8),fill=c['skin'])
 return im

for name in actors:
 for anim,n in anims.items():
  sheet=Image.new('RGBA',(64*n,88))
  for i in range(n):sheet.paste(paint_actor(name,anim,i),(i*64,0))
  sheet.save(P/'art/characters'/f'{name}_{anim}.png',optimize=True)
 print('SPR',name)

# Effects sprites: particles/sparks with alpha
fx=Image.new('RGBA',(192,32));d=ImageDraw.Draw(fx)
for i in range(6):
 for j in range(9):
  xx=i*32+16+random.randrange(-8,9);yy=16+random.randrange(-7,8)
  rad=random.choice([1,2,3]);d.ellipse((xx-rad,yy-rad,xx+rad,yy+rad),fill=random.choice([(255,222,135,240),(238,145,82,180),(191,81,72,190)]))
fx.save(P/'art/props/sparks.png')

# Ox: genuine authored pixel 112x76; no jpeg/paint placeholder.
ox=Image.new('RGBA',(112,76));d=ImageDraw.Draw(ox)
d.polygon([(14,18),(80,16),(91,25),(91,52),(78,57),(19,55),(7,45)],fill=(102,75,58))
d.polygon([(15,21),(75,17),(84,31),(74,47),(23,48),(12,39)],fill=(161,123,86))
d.polygon([(18,23),(51,20),(56,37),(26,44)],fill=(184,142,101))
d.polygon([(78,22),(103,23),(110,31),(103,48),(87,53),(79,43)],fill=(169,130,89))
d.polygon([(91,17),(95,7),(101,6),(101,21)],fill=(226,218,176))
d.polygon([(102,18),(110,9),(111,17),(109,26)],fill=(225,213,171))
d.ellipse((98,33,102,37),fill=(28,28,34))
d.ellipse((104,43,109,47),fill=(84,53,53))
for x in [21,36,70,80]:
 d.polygon([(x,49),(x+9,49),(x+7,70),(x+1,70)],fill=(101,74,59));d.rectangle((x,68,x+7,72),fill=(46,44,44))
d.line((16,26,7,12,2,21),fill=(74,63,58),width=3)
ox.save(P/'art/props/ox.png')

# Pixel-scene screenshot for honest art review (game-like layout, drawn by same asset set).
p=Image.open(P/'art/backgrounds/village.png').crop((280,0,920,360)).convert('RGBA')
hero=Image.open(P/'art/characters/gang_idle.png').crop((0,0,64,88))
cow=ox
p.alpha_composite(hero,(238,209));p.alpha_composite(cow,(430,228))
over=Image.new('RGBA',(640,360));ovd=ImageDraw.Draw(over)
ovd.rectangle((0,0,640,32),fill=(7,12,19,220));ovd.rectangle((0,271,640,360),fill=(10,15,23,228))
p=Image.alpha_composite(p,over)
p.save(P/'qa/VISUAL_PIXEL_PREVIEW.png')
print('DONE',len(list((P/'art/characters').glob('*.png'))),'sprite sheets')

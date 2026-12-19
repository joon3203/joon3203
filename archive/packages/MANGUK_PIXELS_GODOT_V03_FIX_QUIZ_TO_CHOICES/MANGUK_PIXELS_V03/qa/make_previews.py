from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
P=Path(__file__).resolve().parents[1]
fontpath='/usr/share/fonts/truetype/nanum/NanumGothic.ttf'
import subprocess
if not Path(fontpath).exists():
 lst=subprocess.check_output(['fc-match','-f','%{file}','NanumSquare']).decode()
 fontpath=lst.splitlines()[0]

def font(sz):return ImageFont.truetype(fontpath,sz)

# Draw a faithful static composition using the actual scene background and actual sprite frames.
def preview(bg, xoffset, title, text, out):
 b=Image.open(P/'art/backgrounds'/f'{bg}.png').convert('RGBA').crop((xoffset,0,xoffset+640,360))
 # background stays pixels; sprite cels are exactly used by Godot
 for person,x,y,state,idx in [('gang',222,299,'idle',2),('doik',322,299,'idle',3)]:
  sh=Image.open(P/'art/characters'/f'{person}_{state}.png').convert('RGBA')
  cel=sh.crop((idx*64,0,(idx+1)*64,88))
  b.alpha_composite(cel,(x-32,y-88))
 if bg=='village':
  ox=Image.open(P/'art/props/ox.png').convert('RGBA')
  b.alpha_composite(ox,(468,225))
 ov=Image.new('RGBA',b.size,(0,0,0,0)); d=ImageDraw.Draw(ov)
 d.rectangle((0,0,640,33),fill=(14,20,32,241))
 d.rectangle((11,234,628,349),fill=(12,21,32,245),outline=(171,132,91,255),width=1)
 d.rectangle((20,246,136,267),fill=(38,39,42,250))
 d.text((14,6),'亡國의 帳簿',font=font(15),fill=(230,184,128))
 d.text((172,7),title,font=font(13),fill=(244,226,209))
 d.text((29,247),'강윤',font=font(13),fill=(235,190,129))
 d.text((30,278),text,font=font(13),fill=(244,228,207))
 d.text((521,329),'SPACE  1/1',font=font(10),fill=(160,157,153))
 Image.alpha_composite(b,ov).resize((1280,720),Image.Resampling.NEAREST).save(out,optimize=True)
preview('village',270,'제03화  누렁이의 주인','그 사람은 소 한 마리를 지키려 한 것이 아니었다.',P/'qa/PIXEL_VILLAGE_PREVIEW.png')
preview('camp',400,'제01화  죽은 자의 이름','박주언. 열아홉. 이름은 있지만 사인은 없었다.',P/'qa/PIXEL_CAMP_PREVIEW.png')

# animation filmstrip and GIF with genuine cel motion and camera drift
states=[('idle',6),('walk',8),('run',8),('slash',6),('interact',5),('crouch',4)]
canvas=Image.new('RGBA',(64*8,6*105),(16,23,33,255)); d=ImageDraw.Draw(canvas)
for row,(state,n) in enumerate(states):
 src=Image.open(P/'art/characters'/f'gang_{state}.png').convert('RGBA')
 d.text((2,row*105+1),state,font=font(10),fill=(232,194,141))
 for i in range(n):
  cel=src.crop((i*64,0,(i+1)*64,88))
  canvas.alpha_composite(cel,(64*i,row*105+15))
canvas.resize((1024,1260),Image.Resampling.NEAREST).save(P/'qa/SPRITE_MOTION_SHEET.png')

background=Image.open(P/'art/backgrounds/village.png').convert('RGBA').crop((270,0,910,360))
frames=[]
for k in range(24):
 im=background.copy()
 state='idle' if k<8 else 'walk' if k<16 else 'run'
 num=6 if state=='idle' else 8
 tex=Image.open(P/'art/characters'/f'gang_{state}.png').convert('RGBA')
 cel=tex.crop(((k%num)*64,0,(k%num+1)*64,88))
 xx=200 if k<8 else 200+(k-8)*5 if k<16 else 240+(k-16)*11
 im.alpha_composite(cel,(xx,205))
 frames.append(im.resize((960,540),Image.Resampling.NEAREST).convert('RGB'))
frames[0].save(P/'qa/SPRITE_ANIMATION.gif',save_all=True,append_images=frames[1:],duration=110,loop=0,optimize=True)
print('preview generated')

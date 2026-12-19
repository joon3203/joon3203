from PIL import Image,ImageFont,ImageDraw,ImageFilter
from pathlib import Path
R=Path(__file__).resolve().parents[1]
serif='/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc'
sans='/usr/share/fonts/truetype/nanum/NanumSquareR.ttf'
def ft(size,kind='sans'):
 return ImageFont.truetype(serif if kind=='serif' else sans,size)
scene=Image.open(R/'art/world/camp.jpg').convert('RGBA').crop((75,0,1355,720))
hero=Image.open(R/'art/actors/hero_idle.png').crop((244*2,0,244*3,240))
scene.alpha_composite(hero,(350,353))
d=ImageDraw.Draw(scene,'RGBA')
d.rectangle((0,0,1280,101),fill=(6,11,17,190))
d.text((36,27),'망국의 장부',font=ft(35,'serif'),fill=(250,238,223,255))
d.text((38,77),'제1화  죽은 자의 이름',font=ft(19),fill=(225,191,142,255))
d.text((1010,45),'1388 · 위화도',font=ft(20),fill=(198,204,202,255))
d.rounded_rectangle((25,459,1255,696),radius=4,fill=(6,11,18,241),outline=(209,170,107,255),width=2)
p=Image.open(R/'art/actors/portrait_doik.jpg').resize((194,197))
scene.alpha_composite(p.convert('RGBA'),(56,475))
d=ImageDraw.Draw(scene,'RGBA')
d.rectangle((56,475,251,674),outline=(220,176,108,200),width=1)
d.text((294,504),'손도익',font=ft(29,'serif'),fill=(235,195,136,255))
d.text((298,558),'강 서리, 이것 좀 보아라.',font=ft(27),fill=(240,228,209,255))
d.text((298,603),'강변에서 찾은 군적패다. 네가 그 애를 알았을지도 모른다.',font=ft(23),fill=(240,228,209,255))
d.text((1105,664),'▼ 계속',font=ft(19),fill=(235,195,136,255))
d.text((902,704),'※ UI 구성 미리보기 · 엔진 캡처 아님',font=ft(12),fill=(255,255,255,180))
scene.convert('RGB').save(R/'qa/COMPOSED_GAMEPLAY_PREVIEW.jpg',quality=94)
print('preview created')

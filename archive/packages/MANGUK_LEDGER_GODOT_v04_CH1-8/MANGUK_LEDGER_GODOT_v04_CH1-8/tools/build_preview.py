from PIL import Image, ImageDraw, ImageFont, ImageEnhance
from pathlib import Path
P=Path(__file__).resolve().parents[1]; out=Path('/mnt/data/MANGUK_LEDGER_GODOT_v03_preview.png')
canvas=Image.new('RGB',(1536,1060),(17,23,31));d=ImageDraw.Draw(canvas)
font='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc';bold='/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'
F=lambda sz,b=False:ImageFont.truetype(bold if b else font,sz)
d.text((67,30),'망국의 장부',font=F(56,True),fill='#e7d3ac')
d.text((69,105),'제1부  |  비 내리는 위화도   ·   1~3장 구현 이미지',font=F(23),fill='#c2b5a2')
d.line((67,156,1470,156),fill='#74624c',width=2)
scenes=[('camp','제1장 · 위화도 군영','이름을 기록하는 자 · 강윤과 손도익',250,[('gang',340),('doik',490),('jeong',675)]),('road','제2장 · 회군 행렬','돌아가는 길에 서 있는 사람들',380,[('gang',340),('doik',500),('jeong',680)]),('village','제3장 · 덕암리','오탁과 연화 · 군영에 징발된 황소',370,[('gang',310),('otak',475),('yeonhwa',640),('ox',810)])]
for i,(bg,title,subtitle,offset,actors) in enumerate(scenes):
 y=180+i*278
 img=Image.open(P/f'assets/backgrounds/{bg}.png').convert('RGBA').crop((offset,0,offset+1120,360)).resize((1120,220),Image.Resampling.NEAREST)
 canvas.paste(img,(68,y))
 for nm,xx in actors:
  tex=Image.open(P/f'assets/characters/{nm}.png').convert('RGBA')
  if nm=='ox':fr=tex.crop((0,0,120,80)).resize((112,80),Image.Resampling.NEAREST);xpos=xx-56
  else:fr=tex.crop((0,0,48,80)).resize((63,102),Image.Resampling.NEAREST);xpos=xx-31
  canvas.paste(fr,(xpos,y+184-fr.height),fr)
 # right caption panel
 d=ImageDraw.Draw(canvas)
 d.rectangle((1206,y,1468,y+220),fill='#243039',outline='#857454',width=2)
 d.text((1229,y+32),f'{i+1:02d}',font=F(26,True),fill='#cba677')
 # wrap titles
 if i==0:t='위화도의 밤'
 elif i==1:t='돌아가는 군대'
 else:t='돌아갈 곳'
 d.text((1229,y+76),t,font=F(26,True),fill='#ead8b7')
 d.text((1229,y+125),title.split(' · ')[0],font=F(16),fill='#bbac91')
 d.line((1229,y+165,1447,y+165),fill='#6c6050',width=1)
 d.text((1229,y+191),'Godot 4  ·  픽셀 아트',font=F(14),fill='#b4b8b2')
 d.text((80,y+15),title,font=F(25,True),fill='#fff2d7',stroke_width=1,stroke_fill='#171b1b')
 d.text((80,y+53),subtitle,font=F(18),fill='#e5d8c5',stroke_width=1,stroke_fill='#171b1b')
d.text((68,1030),'실제 실행 캡처가 아니라 프로젝트 PNG 에셋으로 합성한 진행 장면 미리보기입니다.',font=F(16),fill='#aab1ac')
canvas.save(out)
print(out, out.stat().st_size)

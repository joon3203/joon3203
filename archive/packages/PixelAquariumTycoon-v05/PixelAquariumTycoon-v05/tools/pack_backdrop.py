"""Compile the generated background into merged pixel rectangles for offline Studio use.
Original PNG is retained; this is a low-resolution runtime representation, not a replacement.
"""
from pathlib import Path
from PIL import Image
r=Path(__file__).resolve().parents[1]
im=Image.open(r/'assets/aquarium-backdrop-source.png').convert('RGB').resize((96,42),Image.Resampling.BOX).quantize(colors=16,dither=Image.Dither.NONE)
palette=im.getpalette();rects=[];previous={}
for y in range(im.height):
 current={};x=0
 while x<im.width:
  c=im.getpixel((x,y));end=x+1
  while end<im.width and im.getpixel((end,y))==c:end+=1
  key=(x,end-x,c)
  if key in previous:
   index=previous[key];rects[index][3]+=1
  else:
   index=len(rects);rects.append([x,y,end-x,1,c+1])
  current[key]=index;x=end
 previous=current
colors=['%02x%02x%02x'%tuple(palette[i*3:i*3+3]) for i in range(16)]
text='-- Compiled from assets/aquarium-backdrop-source.png, generated for this project.\nreturn {width=96,height=42,palette={'+','.join('"'+c+'"' for c in colors)+'},rects={\n'
text+='\n'.join('{'+','.join(map(str,row))+'},' for row in rects)+'\n}}\n'
(r/'src/shared/BackdropData.luau').write_text(text)
print(f'Compiled background: {len(rects)} merged rectangles; 16 colors, 96x42.')

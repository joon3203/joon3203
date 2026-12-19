"""Export existing code-native art and the same Motion offsets used by the game.
16 catalog species x 8 frames x 2 directions, RGBA, no external assets.
"""
from pathlib import Path
from lupa import LuaRuntime
from PIL import Image
import json
r=Path(__file__).resolve().parents[1]
lua=LuaRuntime(unpack_returned_tuples=True)
data=lua.execute((r/'src/shared/SpriteData.luau').read_text())
catalog=lua.execute((r/'src/shared/Catalog.luau').read_text())
motion=lua.execute((r/'src/shared/Motion.luau').read_text())
image=Image.new('RGBA',(256,512));manifest={'cell':[32,16],'atlas':[256,512],'frames':8,'species':{},'source':'Existing code-native SpriteData + Motion; no third-party assets'}
for index,species in enumerate(catalog.Order.Species.values()):
 d=catalog.Species[species];palette=dict(data.palette.items())
 if d.tint:
  for k,v in d.tint.items():palette[k]=v
 rows=list(data[d.sprite].values())
 for direction in range(2):
  for frame in range(8):
   for y,row in enumerate(rows):
    x=0
    while x<len(row):
     c=row[x];end=x
     while end+1<len(row) and end-x<3 and row[end+1]==c:end+=1
     if c!='.':
      dx,dy=motion.offset(d.behavior,x,y,frame)
      for xx in range(x,end+1):
       px=xx+dx if direction==0 else 31-xx-dx;py=y+dy
       if 0<=px<32 and 0<=py<16:
        image.putpixel((frame*32+int(px),(index*2+direction)*16+int(py)),tuple(bytes.fromhex(palette[c]))+(255,))
     x=end+1
 manifest['species'][species]={'right':[0,index*32],'left':[0,index*32+16],'frames':8}
image.save(r/'assets/inhabitants-atlas.png')
(r/'assets/manifest.json').write_text(json.dumps(manifest,indent=2))
# Old SVG encoded only v03's 3-frame sheets; remove it to avoid inconsistent imports.
(r/'assets/inhabitants-atlas.svg').unlink(missing_ok=True)
print('Exported 16 species × 8 frames × 2 directions, 256×512 RGBA.')

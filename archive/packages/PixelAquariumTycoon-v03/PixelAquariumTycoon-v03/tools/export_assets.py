"""Export original code-authored pixel patterns; Python standard library only."""
from pathlib import Path
import re, json, struct, zlib
root=Path(__file__).resolve().parents[1]
source=(root/'src/shared/SpriteData.luau').read_text()
palette=dict(re.findall(r'(\w) = "([a-f0-9]{6})"', source))
names=['guppy','neon','crs','betta','cory','pleco','rasbora','angel','discus']
width,height=96,len(names)*32
pixels=bytearray(width*height*4)
parts=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" shape-rendering="crispEdges">']
manifest={'cell':[32,16],'atlas':[width,height],'species':{},'license':'Original pixel patterns authored for Pixel Aquarium Tycoon. No third-party art.'}
for sy,name in enumerate(names):
    rows=re.findall(r'"([.a-z]+)"',source.split(name+' = {')[1].split('}')[0])
    assert len(rows)==16
    assert all(len(row.rstrip('.'))<=32 for row in rows)
    for facing in range(2):
        for frame in range(3):
            ox=frame*32; oy=sy*32+facing*16
            for y,row in enumerate(rows):
                for x,c in enumerate(row[:32]):
                    if c=='.':continue
                    xx=x if facing==0 else 31-x
                    yy=y+(frame-1 if x<8 else 0)
                    if 0<=yy<16:
                        px,py=ox+xx,oy+yy
                        i=(py*width+px)*4
                        pixels[i:i+4]=bytes.fromhex(palette[c])+b'\xff'
                        parts.append(f'<rect x="{px}" y="{py}" width="1" height="1" fill="#{palette[c]}"/>')
    manifest['species'][name]={'right':[0,sy*32],'left':[0,sy*32+16],'frames':3,'fps':6}
parts.append('</svg>')
(root/'assets/inhabitants-atlas.svg').write_text(''.join(parts))
(root/'assets/manifest.json').write_text(json.dumps(manifest,indent=2))
def chunk(kind,data):
    return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
raw=b''.join(b'\0'+pixels[y*width*4:(y+1)*width*4] for y in range(height))
png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',width,height,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b'')
(root/'assets/inhabitants-atlas.png').write_bytes(png)
print('Exported original SVG + RGBA PNG atlas: 9 base sprites, 3 frames, 2 directions.')

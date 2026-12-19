"""Run actual client code against minimal test doubles and rasterize its GUI tree.
This is an OFFLINE CODE PREVIEW, not a Roblox Studio screenshot.
Requires lupa and Pillow. Generated pictures are development-only test artifacts.
"""
from pathlib import Path
import json,sys,math
from lupa import LuaRuntime
from PIL import Image,ImageDraw,ImageFont
r=Path(__file__).resolve().parents[1]
width,height=map(int,sys.argv[1:3]) if len(sys.argv)>2 else (1440,900)
page=sys.argv[3] if len(sys.argv)>3 else ''
lua=LuaRuntime(unpack_returned_tuples=True);g=lua.globals()
g.VIEW_WIDTH=width;g.VIEW_HEIGHT=height
sources={p.stem:p.read_text() for p in (r/'src').rglob('*.luau')};sources['Main']=sources['Main.client']
g.SOURCE=lambda key:sources[key]
def convert(v):
 if hasattr(v,'items'):return {str(k):convert(x) for k,x in v.items()}
 return v
g.JSON_ENCODE=lambda v:json.dumps(convert(v),sort_keys=True)
lua.execute((r/'tools/mock_roblox.luau').read_text())
lua.execute('''W=require(Services.ReplicatedStorage.Aquarium.World)
Sim=require(Services.ReplicatedStorage.Aquarium.Simulation)
profile=W.new(1000);sim=Sim.new(10);Sim.sync(sim,W.creatures(profile,profile.tanks[1].id),profile.tanks[1])
for i=1,130 do Sim.step(sim,.1) end
StartClient();SendSnapshot(profile,Sim.snapshot(sim),0)
for i=1,30 do Services.RunService.RenderStepped:Fire(1/30) end
''')
if page:assert g.ClickText(page),page
# Exercise each menu without Roblox services. Any Lua exception fails the test.
if page=='QA':pass
nodes=[]
def visible(n):
 if n['_dead'] or n['_p']['Visible']==False:return False
 parent=n['_p']['Parent']
 return visible(parent) if parent is not None else True
for _,n in g.Nodes.items():
 if n['_class'] not in ('Frame','TextLabel','TextButton','TextBox','ScrollingFrame','ImageLabel') or not visible(n):continue
 x,y,w,h,scale=g.Geometry(n)
 if w<=0 or h<=0:continue
 nodes.append((n['_p']['ZIndex'] or 1,n,x,y,w,h,scale))
image=Image.new('RGB',(width,height),'#071c23')
fonts={}
font_path='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
def rgb(c):
 return tuple(max(0,min(255,round(c[k]*255))) for k in ('R','G','B')) if c else (0,0,0)
def clip_for(n):
 rect=(0,0,width,height);p=n['_p']['Parent']
 while p:
  if p['_p']['ClipsDescendants'] or p['_class']=='ScrollingFrame':
   x,y,w,h,_=g.Geometry(p);rect=(max(rect[0],int(x)),max(rect[1],int(y)),min(rect[2],int(x+w)),min(rect[3],int(y+h)))
  p=p['_p']['Parent']
 return rect
for _,n,x,y,w,h,scale in sorted(nodes,key=lambda row:row[0]):
 p=n['_p'];clip=clip_for(n)
 if clip[2]<=clip[0] or clip[3]<=clip[1]:continue
 layer=Image.new('RGBA',image.size);draw=ImageDraw.Draw(layer)
 alpha=round(255*(1-(p['BackgroundTransparency'] or 0)))
 if alpha:draw.rectangle([math.floor(x),math.floor(y),max(math.floor(x),math.ceil(x+w)-1),max(math.floor(y),math.ceil(y+h)-1)],fill=rgb(p['BackgroundColor3'])+(alpha,))
 text=p['Text']
 if text:
  size=max(6,round((p['TextSize'] or 14)*scale))
  if size not in fonts:fonts[size]=ImageFont.truetype(font_path,size)
  font=fonts[size];lines=[]
  for line in str(text).split('\n'):
   if p['TextWrapped']:
    words=line.split(' ');cur=''
    for word in words:
     nextline=cur+' '+word if cur else word
     if cur and draw.textlength(nextline,font=font)>w-4:lines.append(cur);cur=word
     else:cur=nextline
    lines.append(cur)
   else:lines.append(line)
  lh=size+3;ty=y+(h-lh*len(lines))/2
  for line in lines:
   tw=draw.textlength(line,font=font)
   tx=x+2 if p['TextXAlignment']=='Left' else x+(w-tw)/2
   draw.text((tx,ty),line,font=font,fill=rgb(p['TextColor3'])+(255,));ty+=lh
 crop=layer.crop(clip);image.paste(crop,clip[:2],crop)
out=r/'docs'/f'preview-{width}x{height}{"-"+page if page else ""}.png';image.save(out)
print(f'{out.name}: {len(nodes)} visible GUI nodes. Actual client sources executed with test doubles.')
# Validate navigation is executable at each viewport, including all shops/management paths.
for title in ['Shop','Layout','Water','Livestock','Scape','Equipment','Breeding','Settings','Premium']:
 assert g.ClickText(title),title
print('All 9 management menu callbacks executed without Lua exceptions.')

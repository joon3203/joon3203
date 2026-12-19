"""Static verification ONLY: does not compile/run Godot. Requires pillow."""
from pathlib import Path
from PIL import Image
import json,re,collections,sys
root=Path(__file__).resolve().parents[1]
errors=[]
def check(x,msg):
 if not x:errors.append(msg)
for p in ['project.godot','scenes/main.tscn','scripts/main.gd','data/part1.json']:
 check((root/p).exists(),f'missing: {p}')
try: story=json.loads((root/'data/part1.json').read_text())
except Exception as e: errors.append('Story JSON broken: '+str(e));story={'chapters':[]}
chapters=story['chapters'];types=collections.Counter()
check(len(chapters)==10,f'expected 10 chapters, got {len(chapters)}')
for ci,ch in enumerate(chapters):
 check(ch.get('title'),f'episode {ci+1} missing title')
 check((root/f'art/world/{ch.get("location")}.jpg').exists(), f'episode {ci+1} missing background')
 for si,step in enumerate(ch.get('steps',[])):
  typ=step.get('type');types[typ]+=1
  check(typ in {'cutscene','narrate','talk','investigate','choice','record','encounter'}, f'unknown step type ep{ci+1} #{si}: {typ}')
  if typ=='choice':
   check(2<=len(step.get('options',[]))<=4,f'malformed choices {ci+1}#{si}')
   check(len(step.get('options',[]))==len(step.get('reactions',[])),f'missing reactions {ci+1}#{si}')
  if typ=='record':check(step.get('official') and step.get('personal'),f'record incomplete {ci+1}#{si}')
  if typ=='investigate':check(step.get('title') and step.get('evidence'),f'evidence incomplete {ci+1}#{si}')
  if typ=='encounter':check(step.get('hits',0)>0,f'encounter incomplete {ci+1}#{si}')
check(types.get('quiz',0)==0 and types.get('reason',0)==0,'quiz steps remain')
for zone in ['camp','river','village','detention','forest','fortress','infirmary','courtyard','archive','capital']:
 p=root/f'art/world/{zone}.jpg'
 check(p.exists(),f'missing world {zone}')
 if p.exists():check(Image.open(p).size==(2560,720),f'wrong world size {zone}')
for name in ['oath','village','battle','evidence','testimony','ledger','tragedy','sorrow','capital','river']:
 p=root/f'art/cutscenes/{name}.jpg';check(p.exists(),f'missing cutscene {name}')
for name in ['idle','walk','run','interact','crouch']:
 p=root/f'art/actors/hero_{name}.png';check(p.exists(),f'missing hero sheet {name}')
 if p.exists():
  im=Image.open(p);check(im.size==(1952,240),f'wrong sheet dimensions {name}')
  if im.mode=='RGBA':
   for i in range(8):
    check(im.crop((244*i,0,244*(i+1),240)).getbbox() is not None,f'empty animation frame {name}:{i}')
for name in ['doik','jeong','guard','seo','otak']:
 check((root/f'art/actors/{name}.png').exists(),f'missing npc sprite {name}')
for name in ['gang','doik','jeong','han','guard','seo','yu','otak','yeonhwa']:
 check((root/f'art/actors/portrait_{name}.jpg').exists(),f'missing npc portrait {name}')
for name in ['rain','ambience']:
 check((root/f'audio/{name}.wav').exists(),f'missing sound {name}')
script=(root/'scripts/main.gd').read_text()
# Balanced delimiters out of comment/string; not full GDScript compile
stack=[];string=False;escaped=False;in_comment=False
pair={')':'(',']':'[','}':'{'}
for n,ch in enumerate(script):
 if ch=='\n':in_comment=False
 if in_comment:continue
 if string:
  if escaped:escaped=False
  elif ch=='\\':escaped=True
  elif ch=='"':string=False
  continue
 if ch=='#':in_comment=True;continue
 if ch=='"':string=True;continue
 if ch in '([{':stack.append((ch,n))
 elif ch in ')]}':
  if not stack or stack[-1][0]!=pair[ch]:errors.append(f'unbalanced bracket near offset {n}')
  else:stack.pop()
check(not stack,'unclosed brackets');check(not string,'unclosed string')
for f in ['_start_game','_enter_step','_draw_world','_draw_cutscene','_draw_choice','_draw_record','_draw_journal','_save','_load_save','_draw_combat']:
 check('func '+f+'(' in script,'missing game function '+f)
print('CHAPTERS:',len(chapters))
print('STORY_STEPS:',sum(types.values()))
print('STEP_TYPES:',dict(types))
print('VISUAL_ASSETS:',len(list((root/'art').rglob('*.jpg')))+len(list((root/'art').rglob('*.png'))))
print('STATIC_ERRORS:',len(errors))
for e in errors:print('ERROR:',e)
print('NOTE: Godot editor/runtime is unavailable in this environment; compile and end-to-end gameplay were NOT tested.')
sys.exit(1 if errors else 0)

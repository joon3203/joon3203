"""Offline data and storyline contract checks (not a Godot engine execution test)."""
from pathlib import Path
from PIL import Image
import re
r=Path(__file__).resolve().parents[1]; script=(r/'scripts/main.gd').read_text()
assets=['tent','camp','river','flood','dawn','road','village','village_night','homestead','march_camp']
for name in assets:
 p=r/f'assets/backgrounds/{name}.png'; assert p.exists(),name
 with Image.open(p) as im: assert im.height==360 and im.width>=640
for name in ['gang','doik','jeong','han','yubaek','soldier','otak','widow','yeonhwa','courier']:
 for suffix in ['','_left']:
  p=r/f'assets/characters/{name}{suffix}.png';assert p.exists(),p
  with Image.open(p) as im:assert im.size==(240,80),p
with Image.open(r/'assets/characters/ox.png') as im: assert im.size==(600,80)
# Get trigger case names and references
cases=set()
for line in script.splitlines():
 m=re.match(r'^\t\t"([A-Za-z_0-9]+)"(?:,\s*"([A-Za-z_0-9]+)")*:',line)
 if m:
  case_str=line.strip().split(':')[0]
  for t in re.findall(r'"([A-Za-z_0-9]+)"',case_str):cases.add(t)
refs=set(re.findall(r'"event":\s*"([A-Za-z_0-9]+)"',script))
refs.update(re.findall(r'show_dialogue\([^\n]*?,\s*\[[^\n]*?\],\s*\[\],\s*"([A-Za-z_0-9]+)"\)',script))
missing=refs-cases
assert not missing,f'Missing trigger handlers: {missing}'
# approximate bracket matching ignoring comments and quotes
stack=[]; q=None;escaped=False
for j,c in enumerate(script):
 if q:
  if escaped:escaped=False
  elif c=='\\':escaped=True
  elif c==q:q=None
 else:
  if c in ['"',"'"]:q=c
  elif c in '([{':stack.append((c,j))
  elif c in ')]}':
   assert stack, f'unmatched close {c} at {j}'
   opening,start=stack.pop()
   assert {'(':')','[':']','{':'}'}[opening]==c,(opening,c,start,j)
assert not stack,stack[-3:]
assert script.count('"village"')>4
assert all(x in script for x in ['"requisition_accept"','"night_intervene"','"widow_truth"','"otak_keep"','"accusation_reveal"'])
print('PASS: art dimensions, resources, scripted events, GDScript bracket balance, chapter3 states')
print('Event handlers',len(cases),'event references',len(refs),'file lines',len(script.splitlines()))

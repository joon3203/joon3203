"""Static, engine-independent asset/reference checks.
This does NOT replace launching the project with Godot 4.x.
"""
from pathlib import Path
from PIL import Image, ImageChops
import re
root=Path(__file__).resolve().parents[1]
script=(root/'scripts/main.gd').read_text()
assert (root/'project.godot').exists() and (root/'scenes/main.tscn').exists()
assert 'var portraits_left: Dictionary' in script
assert 'var sprite: Texture2D = portraits_left[name] if orientation < 0 else portraits[name]' in script
assert 'elif key == KEY_Q:' in script
assert '"facing": facing' in script and 'data.get("facing", 1)' in script
assert 'draw_texture_rect_region(sprite, Rect2(sx - 24.0' in script
assert '48.0, 80.0' in script
names=['gang','doik','jeong','han','yubaek','soldier']
for name in names:
 right=Image.open(root/f'assets/characters/{name}.png').convert('RGBA')
 left=Image.open(root/f'assets/characters/{name}_left.png').convert('RGBA')
 assert right.size==(5*48,80) and left.size==(5*48,80)
 frames=[right.crop((j*48,0,(j+1)*48,80)) for j in range(5)]
 assert any(ImageChops.difference(frames[0],f).getbbox() for f in frames[1:]),f'Not animated: {name}'
 for j in range(5):
  actual=left.crop((j*48,0,(j+1)*48,80))
  assert ImageChops.difference(actual,frames[j].transpose(Image.Transpose.FLIP_LEFT_RIGHT)).getbbox() is None, f'Bad flip: {name}/{j}'
for name,w in [('tent',780),('camp',1760),('river',1100),('flood',1050),('dawn',1400)]:
 im=Image.open(root/f'assets/backgrounds/{name}.png')
 assert im.size==(w,360)
for audio in ['rain','theme','dawn']:
 assert (root/f'assets/audio/{audio}.wav').is_file()
assert script.count('func actor(')==1
assert all(x in script for x in ['"knot"','"corpse"','"yubaek"','"record_unknown"','"private_keep"','"start_flood"','"ending"'])
print('PASS: 6 unique animated character sheets + 6 correct mirrored sheets')
print('PASS: 5 backgrounds, 3 audio files, dialogue/quest/ledger event references')
print('PASS: direction input, facing persistence, atlas dimensions and Godot paths')
print('NOT TESTED: Godot runtime/editor import (Godot executable unavailable)')

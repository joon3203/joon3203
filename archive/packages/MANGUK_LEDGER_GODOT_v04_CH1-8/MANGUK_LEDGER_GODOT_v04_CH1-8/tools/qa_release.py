"""Release QA for assets, dialogue dispatch, story flow invariants, sprite orientation, escort math.
This test suite does NOT claim to execute the Godot engine. Run editor/engine smoke test separately.
"""
from __future__ import annotations
import math, re, runpy
from pathlib import Path
from PIL import Image, ImageChops
r = Path(__file__).resolve().parents[1]
s = (r/'scripts/main.gd').read_text(encoding='utf-8')

# Old project static contract
runpy.run_path(str(r/'tools/test_project.py'))

# Multiple-choice options must never have orphaned handlers
case_label_re = re.compile(r'^\t\t((?:"[a-z_0-9]+"(?:,\s*)?)+):', re.M)
handlers=set()
for match in case_label_re.finditer(s):
    handlers.update(re.findall(r'"([a-z_0-9]+)"',match.group(1)))
choices = re.findall(r'\{"label":\s*"[^"]+",\s*"event":\s*"([a-z_0-9]+)"\}',s)
assert choices and set(choices).issubset(handlers), (set(choices)-handlers)
print(f'PASS: {len(choices)} choice paths reference real handlers')

# Every stage referenced by set_stage() has background, and every scene appears in world_width().
stages = set(re.findall(r'set_stage\("([a-z_]+)"',s))
required_stages={'tent','camp','river','flood','road','village','village_night','homestead','march_camp','interlude','ending'}
assert required_stages.issubset(stages), (required_stages-stages)
for stage in stages-{'ending','interlude'}:
    assert f'"{stage}"' in s[s.index('func world_width()'):s.index('func _unhandled_input')]
    if stage not in {'capital_gate','capital_street','infirmary','archive','sealed_house','hideout'}:
        assert (r/f'assets/backgrounds/{stage}.png').is_file()
print(f'PASS: {len(stages)} stage transitions and chapter-end states')

# Left-facing sprites are per-frame mirrors, not whole-sheet reversals.
for name in ['gang','doik','jeong','han','yubaek','soldier','otak','widow','yeonhwa','courier']:
    original = Image.open(r/f'assets/characters/{name}.png').convert('RGBA')
    left = Image.open(r/f'assets/characters/{name}_left.png').convert('RGBA')
    for i in range(5):
        expected=original.crop((i*48,0,(i+1)*48,80)).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        actual=left.crop((i*48,0,(i+1)*48,80))
        assert ImageChops.difference(expected,actual).getbbox() is None, (name,i)
print('PASS: 10 actors × 5 sprite frames independently reverse correctly')

# A fast-running player cannot permanently break the cow escort.
assert 'if absf(player_x - ox_x) < 220.0 and player_x > ox_x' not in s
assert 'var ox_speed: float = 85.0' in s
for speed in [112.0,165.0]:
    x=1250.0; ox=1250.0;dt=1/60
    for _ in range(int(30/dt)):
        x=min(1775.0, x+speed*dt)
        gap=x-ox
        if gap>78:
            ospeed=85 if gap<135 else 145 if gap<230 else 185
            target=x-78
            ox=target if ospeed*dt>=abs(target-ox) else ox+math.copysign(ospeed*dt,target-ox)
    assert ox>=1550 and x-ox<=225, (speed,x,ox)
print('PASS: cow escort reaches exit after walking and sprinting, without a proximity soft-lock')

# In choice panels SPACE must not be one of the confirmation keys.
choice_section=s[s.index('if dialogue_open:',s.index('func _unhandled_input')):s.index('if pause_open:',s.index('func _unhandled_input'))]
assert 'if key == KEY_ENTER or key == KEY_E:' in choice_section
assert 'if key == KEY_ENTER or key == KEY_SPACE or key == KEY_E:' not in choice_section
print('PASS: SPACE cannot accidentally confirm the first dialogue choice')

# New game truly resets transient physics, and saved data has migration-safe bounds.
assert '"save_version": 32' in s
for key in ('walk_clock = 0.0','flood_time = 40.0','jump_y = 0.0','hazard_cooldown = 0.0'):
    assert key in s[s.index('func new_game'):s.index('func _process')],key
assert 'player_x = clampf(player_x, 32.0, world_width() - 32.0)' in s
assert 'if stage == "interlude":' in s[s.index('func load_save()'):s.index('func draw_text(')]
print('PASS: new-game reset, autosave safeguards, interlude resume and stage bounds')

print('ALL RELEASE STATIC CHECKS PASSED (Godot runtime not executed)')

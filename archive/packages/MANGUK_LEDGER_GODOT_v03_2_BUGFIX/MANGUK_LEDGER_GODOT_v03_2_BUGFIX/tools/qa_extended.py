"""Offline regression tests for v0.3.2. Does not parse/execute GDScript with Godot.

Usage: python3 tools/qa_extended.py
This suite checks source contracts and independent Python reproductions of movement math.
The Godot engine smoke test is separate: bash tools/verify_in_godot.sh
"""
from __future__ import annotations
import math
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
s = (root / 'scripts/main.gd').read_text(encoding='utf-8')


def code_of(name: str) -> str:
    match = re.search(r'^func ' + re.escape(name) + r'\(.*?\)\s*(?:->\s*\w+)?\s*:', s, re.M)
    assert match, f'missing method {name}'
    start = match.end()
    next_match = re.search(r'^func ', s[start:], re.M)
    return s[start:start + next_match.start()] if next_match else s[start:]


def event_of(name: str) -> str:
    trigger = code_of('trigger')
    label = re.search(r'^\t\t"' + re.escape(name) + r'"(?:,|:)', trigger, re.M)
    assert label, f'not handled: {name}'
    next_case = re.search(r'^\t\t(?:"[a-z0-9_]+"|_):', trigger[label.end():], re.M)
    return trigger[label.start():label.end() + next_case.start()] if next_case else trigger[label.start():]

# Scenario 1: identity investigation must involve the actual witness.
clue = code_of('clue')
assert 'evidence.has("witness") and evidence_count() >= 2' in clue
assert 'if phase == 2 and evidence_count() >= 2:' not in clue
for clues, expected in [({'knot','corpse'},False),({'corpse','footprints'},False),({'witness'},False),({'witness','knot'},True),({'witness','corpse'},True),({'witness','footprints'},True)]:
    solved = 'witness' in clues and len(clues) >= 2
    assert solved is expected, (clues, solved)
print('PASS: witness + independent clue required to identify Park Ju-eon')

# Scenario 2: character relations or future deaths are not shown before discovery.
ledger = code_of('draw_ledger')
assert 'if evidence.has("witness") or phase >= 3:' in ledger
assert 'if phase >= 12:' in ledger
assert 'var ox_record_text: String = "아직 마을의 기록을 확인하지 않았다."' in ledger
print('PASS: ledger hides undiscovered identity and village tragedy')

# Scenario 3: irreversible choices persist and cannot be overwritten by re-talking.
for flag in ('march_opinion','jeong_hope','child_answer'):
    assert f'flags.has("{flag}")' in code_of('trigger'), flag
for event in ('road_jeong_hope','child_lie','widow_truth','grain_leave','march_lives'):
    assert 'autosave()' in event_of(event), event
print('PASS: major character decisions have replay protection and an immediate save')

# Scenario 4: resumable saves include dialogue line, choice options and pending after-event.
save = code_of('autosave')
load = code_of('load_save')
input_handler = code_of('_unhandled_input')
for item in ['"save_version": 32','"dialogue": dialogue_snapshot','dialogue_lines.duplicate(true)','dialogue_choices.duplicate(true)', 'dialogue_event', '"choice_cursor"']:
    assert item in save, item
for item in ['data.get("dialogue", {})','saved_dialogue.get("event", "")','dialogue_cursor = clampi','flags["choice_cursor"] = clampi']:
    assert item in load, item
assert 'if key == KEY_F5:' in input_handler[:input_handler.index('if dialogue_open:')]
assert 'autosave()' in event_of('start_flood')
assert code_of('load_save').index('if stage == "interlude":') < code_of('load_save').index('var saved_dialogue: Variant')
assert 'if int(data.get("save_version", 31)) < 32 and phase == 3 and not evidence.has("witness"):' in load
print('PASS: pending dialogue, choices, F5, and compatibility with old saves')

# Scenario 5: world hotspots are reachable at either travel direction.
widths={'tent':780,'camp':1760,'river':1100,'flood':1050,'road':1780,'village':1900,'village_night':1900,'homestead':1020,'march_camp':1150}
sections={}
hotspot_fun=code_of('get_hotspots')
for stage in widths:
    label=re.search(r'^\t\t"'+stage+r'"(?:,|:)',hotspot_fun,re.M)
    if stage == 'village_night':
        label=re.search(r'^\t\t"village_night"(?:,|:)',hotspot_fun,re.M)
    if not label: raise AssertionError(f'missing hotspot stage {stage}')
    nxt=re.search(r'^\t\t"[a-z_]+"(?:,|:)',hotspot_fun[label.end():],re.M)
    chunk=hotspot_fun[label.start():label.end()+nxt.start()] if nxt else hotspot_fun[label.start():]
    positions = [float(x) for x in re.findall(r'"x":\s*([0-9]+(?:\.[0-9]+)?)',chunk)]
    for x in positions:
        reach = min(widths[stage]-32,max(32,x))
        assert abs(x-reach)<67, (stage,x,reach)
    sections[stage]=len(positions)
print('PASS: all constant-position interaction hotspots reachable',sections)

# Scenario 6: flood running without jump hits every log, even with coarse frame steps.
def simulate_flood(dt: float, jump: bool):
    player_x, jump_y, jump_speed, cooldown = 100., 0., 0., 0.
    hits=set()
    for _ in range(int(12/dt)):
        prior=player_x
        if jump and jump_y == 0 and any(0 < ob-player_x <= 57 for ob in (350.,505.,655.)):
            jump_y=-1.;jump_speed=-305.
        player_x=min(1018,player_x+165*dt)
        if jump_y < 0 or jump_speed < 0:
            jump_y += jump_speed*dt
            jump_speed += 670*dt
            if jump_y > 0:
                jump_y=0.;jump_speed=0.
        cooldown=max(0,cooldown-dt)
        for obstacle in (350.,505.,655.):
            swept=(prior <= obstacle+16 and player_x >= obstacle-16)
            if swept and jump_y > -21 and cooldown <= 0:
                hits.add(obstacle)
                player_x=max(40,obstacle-43)
                cooldown=.20
        if player_x >= 840: break
    return hits,player_x
for dt in (1/60,1/30,1/15):
    hits,pos=simulate_flood(dt,False)
    assert 350. in hits and pos < 350., (dt,hits,pos)
print('PASS: first hazard consistently blocks an unprotected run at 60/30/15 FPS')
for dt in (1/60,1/30,1/15):
    hits,pos=simulate_flood(dt,True)
    assert not hits and pos >= 840, (dt,hits,pos)
print('PASS: properly timed jumps can cross every flood hazard at 60/30/15 FPS')

# Scenario 7: game-specific rain not drawn inside the tents and home.
assert 'stage not in ["homestead", "tent", "march_camp"]: draw_rain()' in code_of('_draw')
print('PASS: on-screen rain excluded from indoor environments')
print('ALL EXTENDED SOURCE-CONTRACT AND MODEL REGRESSION CHECKS PASSED; ENGINE TEST STILL REQUIRED')

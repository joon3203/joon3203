#!/usr/bin/env python3
"""Best-effort STATIC release QA; not a Roblox Studio execution test."""
from pathlib import Path
import ctypes, xml.etree.ElementTree as ET, re, json
ROOT=Path(__file__).resolve().parent
S={p.name:p.read_text('utf-8') for p in ROOT.rglob('*.lua') if '/src/' in str(p)}
assert set(S)=={'Config.lua','World.lua','Game.server.lua','Client.client.lua'}
CFG=S['Config.lua']; GAME=S['Game.server.lua']; CLIENT=S['Client.client.lua']; WORLD=S['World.lua']
assert CFG.count('name = "')==6 or CFG.count('title = "')==6  # six explicitly-authored tiers
tier_items=re.findall(r'items\s*=\s*{([^}]*)}',CFG)
assert len(tier_items)==6 and all(len(re.findall(r'"([^"]+)"',contents))==10 for contents in tier_items)  # 6*10 descriptions
assert CFG.count('{id="')>=8+4+4+4+5
assert 'Config.MAX_RESEARCH = 500' in CFG
assert 'ProcessReceipt=processReceipt' in GAME
assert 'store:UpdateAsync' in GAME
assert 'withLock' in GAME
assert 'Config.ContractGoal' in CLIENT
assert 'StrategicMap' in CLIENT
assert 'World.BuildResearch' in WORLD
assert 'World.Animate' in WORLD
assert 'SAVE_PRESET' in CLIENT and 'SAVE_PRESET' in GAME
assert 'HIDE HUD' in CLIENT
# Check Lua grammar by converting only Luau's augmented assignment syntax.
lib=ctypes.CDLL('liblua5.4.so.0')
lib.luaL_newstate.restype=ctypes.c_void_p
lib.luaL_loadbufferx.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_size_t,ctypes.c_char_p,ctypes.c_char_p]
lib.luaL_loadbufferx.restype=ctypes.c_int
lib.lua_close.argtypes=[ctypes.c_void_p]
lib.lua_tolstring.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.POINTER(ctypes.c_size_t)]
lib.lua_tolstring.restype=ctypes.c_char_p
for name,code in S.items():
    translated=re.sub(r'(?P<lhs>\b[A-Za-z_][\w.\[\]]*)\s*(?P<op>\+|-)=\s*',lambda m:f'{m["lhs"]} = {m["lhs"]} {m["op"]} ',code)
    lua=lib.luaL_newstate()
    b=translated.encode()
    rc=lib.luaL_loadbufferx(lua,b,len(b),name.encode(),None)
    if rc:
        error=lib.lua_tolstring(lua,-1,None)
        raise AssertionError(f'{name} syntax failed: {error!r}')
    lib.lua_close(lua)
place=ROOT/'DuneArmoryTycoon.rbxlx'
root=ET.fromstring(place.read_bytes())
assert root.tag=='roblox'
emb={}
for item in root.iter('Item'):
    props=item.find('Properties')
    if props is None:continue
    name=props.find('string[@name="Name"]')
    source=props.find('ProtectedString[@name="Source"]')
    if name is not None and source is not None:emb[name.text]=source.text
assert emb=={'Config':CFG,'World':WORLD,'Game':GAME,'Client':CLIENT}
assert (ROOT/'INSTALL_COMMAND_BAR.lua').stat().st_size>100_000
assert (ROOT/'QA_STUDIO_COMMAND_BAR.lua').exists()
report={'release':'1.1.0','test_type':'static-only','embedded_sources':list(emb),'upgrades':60,'research_levels':500,
        'verified':'Lua 5.4-compatible syntax conversion, project XML parse, source-byte equality, structural invariants',
        'not_verified':['Roblox Studio Play','Roblox networking','DataStore persistence','Marketplace real purchase','visual performance and asset licenses']}
(ROOT/'STATIC_QA_RESULT.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
print('STATIC QA PASSED',json.dumps(report,ensure_ascii=False))

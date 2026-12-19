from pathlib import Path
import ctypes, re
lib=ctypes.CDLL('liblua5.4.so.0')
lib.luaL_newstate.restype=ctypes.c_void_p
lib.luaL_loadbufferx.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_size_t,ctypes.c_char_p,ctypes.c_char_p]
lib.luaL_loadbufferx.restype=ctypes.c_int
lib.lua_tolstring.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.POINTER(ctypes.c_size_t)]
lib.lua_tolstring.restype=ctypes.c_char_p
lib.lua_close.argtypes=[ctypes.c_void_p]
root=Path(__file__).resolve().parent
all_ok=True
for file in sorted(root.joinpath('src').rglob('*.lua')):
    text=file.read_text()
    # Translate Luau compound assignment to Lua 5.4 purely to check grammar structure.
    translated=re.sub(r'(?P<lhs>\b[A-Za-z_][\w.\[\]]*)\s*(?P<op>\+|-)=\s*',lambda m: f'{m.group("lhs")} = {m.group("lhs")} {m.group("op")} ',text)
    state=lib.luaL_newstate()
    data=translated.encode('utf-8')
    rc=lib.luaL_loadbufferx(state,data,len(data),file.name.encode('utf-8'),None)
    if rc:
        print('SYNTAX ERROR',file)
        print(lib.lua_tolstring(state,-1,None).decode())
        all_ok=False
    else:
        print('GRAMMAR OK',file.relative_to(root), 'lines',text.count('\n')+1)
    lib.lua_close(state)
if not all_ok:raise SystemExit(1)

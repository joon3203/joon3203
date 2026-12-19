"""Execute original domain sources in Lua 5.4 via lupa. Not a Roblox engine test.
pip install lupa==2.8 ; python tools/test_domain.py
"""
from pathlib import Path
from lupa import LuaRuntime
r=Path(__file__).resolve().parents[1]
lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute('''math.clamp=function(x,a,b) return math.max(a,math.min(b,x)) end
Random={new=function(seed)
 local s={seed=math.max(1,seed or 1)}
 function s:NextNumber(a,b) self.seed=(self.seed*16807)%2147483647;return a+(b-a)*self.seed/2147483647 end
 function s:NextInteger(a,b) return math.floor(self:NextNumber(a,b+1)) end
 return s
end}''')
modules={}
for name,path in [('Experience','shared/Experience'),('Genetics','shared/Genetics'),('Catalog','shared/Catalog'),('Config','shared/Config'),('World','shared/World'),('Simulation','shared/Simulation'),('Repository','server/Repository')]:
    text=(r/'src'/f'{path}.luau').read_text()
    text=text.replace('require(script.Parent.Experience)','ExperienceModule').replace('require(script.Parent.Genetics)','GeneticsModule').replace('require(script.Parent.Catalog)','CatalogModule').replace('require(script.Parent.Config)','ConfigModule').replace('require(game:GetService("ReplicatedStorage").Aquarium.World)','WorldModule')
    modules[name]=lua.execute(text);lua.globals()[name+'Module']=modules[name]
# Parse ALL shipped Luau (currently Lua-compatible syntax), including UI/server code.
parse=lua.eval('function(s,n) local f,e=load(s,n);assert(f,e);return true end')
for file in r.rglob('*.luau'): parse(file.read_text(),str(file.relative_to(r)))
suite=lua.execute((r/'tests/Domain.spec.luau').read_text())
suite(modules['World'],modules['Simulation'],modules['Repository'])
print('Syntax parsed for all Luau files; Roblox services/GUI not executed.')

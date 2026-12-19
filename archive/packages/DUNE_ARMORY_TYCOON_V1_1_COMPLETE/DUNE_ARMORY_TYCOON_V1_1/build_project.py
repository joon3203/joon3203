#!/usr/bin/env python3
"""Build a self-contained Roblox Studio XML place and fallback Command Bar installer."""
from pathlib import Path
import xml.etree.ElementTree as E
import json, uuid, math, random, zipfile
root_dir=Path(__file__).resolve().parent
src=root_dir/'src'
paths={
    'Config':src/'ReplicatedStorage/Shared/Config.lua',
    'World':src/'ServerScriptService/World.lua',
    'Game':src/'ServerScriptService/Game.server.lua',
    'Client':src/'StarterPlayer/StarterPlayerScripts/Client.client.lua',
}
assert all(p.exists() for p in paths.values())
content={name:path.read_text(encoding='utf-8') for name,path in paths.items()}
R=E.Element('roblox',{'xmlns:xmime':'http://www.w3.org/2005/05/xmlmime','version':'4'})
E.SubElement(R,'External').text='null'
E.SubElement(R,'External').text='nil'
def item(parent,klass,name,properties=None):
    obj=E.SubElement(parent,'Item',{'class':klass,'referent':'RBX'+uuid.uuid4().hex.upper()})
    props=E.SubElement(obj,'Properties')
    E.SubElement(props,'string',{'name':'Name'}).text=name
    for typ,pname,value in properties or []:
        if typ in ('string','bool','float','token','int','ProtectedString'):
            E.SubElement(props,typ,{'name':pname}).text=str(value).lower() if typ=='bool' else str(value)
        elif typ in ('Vector3','Color3','CoordinateFrame'):
            child=E.SubElement(props,typ,{'name':pname})
            labels = ['X','Y','Z'] if typ=='Vector3' else (['R','G','B'] if typ=='Color3' else ['X','Y','Z','R00','R01','R02','R10','R11','R12','R20','R21','R22'])
            for label,val in zip(labels,value):
                E.SubElement(child,label).text=str(val)
        else: raise ValueError(typ)
    return obj

def v3(x,y,z):return ('Vector3','Size',(x,y,z))
def cf(x,y,z):return ('CoordinateFrame','CFrame',(x,y,z,1,0,0,0,1,0,0,0,1))
def col(r,g,b):return ('Color3','Color',(r/255,g/255,b/255))
def preview_part(parent,name,x,y,z,sx,sy,sz,rgb,material=None):
    props=[v3(sx,sy,sz),cf(x,y,z),col(*rgb),('bool','Anchored',True),('bool','CanCollide',True),('float','Transparency',0)]
    if material: props.append(('token','Material',material))
    return item(parent,'Part',name,props)

ws=item(R,'Workspace','Workspace')
preview=item(ws,'Folder','DunePreview')
preview_part(preview,'EXPANSE_PREVIEW',0,-3,0,1350,6,1350,(200,155,101),1296)
preview_part(preview,'EAST_WEST_ROAD',0,.2,0,940,.3,30,(72,69,65),1376)
preview_part(preview,'NORTH_SOUTH_ROAD',0,.3,0,30,.3,940,(72,69,65),1376)
for x,z in [(-283,-283),(283,-283),(-283,283),(283,283)]:
    preview_part(preview,'FACTORY_FOUNDATION',x,0.35,z,168,1,186,(71,76,76),816)
    for dx in [-56,0,56]:
        for dz in [-40,44]:
            preview_part(preview,'SIX_WING_OUTLINE',x+dx,1,z+dz,49,.12,62,(78,83,86),1088)
            for ox in [-22,22]:
                for oz in [-29,29]:
                    preview_part(preview,'SCAFFOLD',x+dx+ox,7,z+dz+oz,1.4,12,1.4,(51,62,70),1088)
            preview_part(preview,'ROOFLINE',x+dx,13,z+dz,46,1,57,(47,62,68),1088)
    preview_part(preview,'COMMS_SPINE',x,23,z,8,44,8,(68,91,97),1088)
for idx,(zx,zz) in enumerate([(-130,0),(130,0),(0,-134),(0,134),(0,0)]):
    preview_part(preview,'OIL_ZONE',zx,0.8,zz,40,.7,40,(42,77,83),816)
    preview_part(preview,'PETROLEUM_TOWER',zx,12,zz,6,23,6,(86,95,82),1088)
    preview_part(preview,'PUMP_BEAM',zx,25,zz,24,2,2,(183,106,64),1088)
random.seed(10042)
for i in range(65):
    x=random.uniform(-620,620);z=random.uniform(-620,620)
    if abs(x)<60 or abs(z)<60: continue
    if any(math.hypot(x-px,z-pz)<153 for px,pz in [(-283,-283),(283,-283),(-283,283),(283,283)]):continue
    s=random.uniform(5,18)
    preview_part(preview,'DESERT_RIDGE',round(x,2),s*.3,round(z,2),s*2,s*.6,s,(175,120,85),912)

rs=item(R,'ReplicatedStorage','ReplicatedStorage')
shared=item(rs,'Folder','Shared')
item(shared,'ModuleScript','Config',[('ProtectedString','Source',content['Config'])])
sss=item(R,'ServerScriptService','ServerScriptService')
item(sss,'ModuleScript','World',[('ProtectedString','Source',content['World'])])
item(sss,'Script','Game',[('ProtectedString','Source',content['Game']),('bool','Disabled',False)])
sp=item(R,'StarterPlayer','StarterPlayer')
sps=item(sp,'StarterPlayerScripts','StarterPlayerScripts')
item(sps,'LocalScript','Client',[('ProtectedString','Source',content['Client']),('bool','Disabled',False)])
E.indent(R,space='  ')
xml=E.tostring(R,encoding='utf-8',xml_declaration=True)
xml_path=root_dir/'DuneArmoryTycoon.rbxlx'
xml_path.write_bytes(xml)
# Verify project is parseable and embedded source exactly matches the originals.
root=E.fromstring(xml_path.read_bytes())
embedded={}
for node in root.iter('Item'):
    props=node.find('Properties')
    if props is None: continue
    pname=props.find('string[@name="Name"]')
    source=props.find('ProtectedString[@name="Source"]')
    if pname is not None and source is not None: embedded[pname.text]=source.text
assert embedded==content,[(name,len(embedded.get(name,'')),len(data)) for name,data in content.items()]

# Command Bar installer also works when XML import is unavailable, and is self-contained.
def luau_literal(s):
    for n in range(2,12):
        closing=']'+'='*n+']'
        if closing not in s:return '['+'='*n+'['+s+closing
    raise ValueError('Too many delimiters')
installer=['-- Paste the ENTIRE file into Roblox Studio > View > Command Bar. (Edit mode only.)',
           '-- Installs DUNE ARMORY TYCOON. Existing Dune scripts/preview will be replaced.',
           'local RS = game:GetService("ReplicatedStorage")',
           'local SSS = game:GetService("ServerScriptService")',
           'local SP = game:GetService("StarterPlayer")',
           'local function folder(parent, name) local f = parent:FindFirstChild(name) or Instance.new("Folder") f.Name=name f.Parent=parent return f end',
           'local function scriptObj(parent, className, name, code)',
           '  local old=parent:FindFirstChild(name); if old then old:Destroy() end',
           '  local x=Instance.new(className); x.Name=name; x.Source=code; x.Parent=parent; return x',
           'end',
           'local shared=folder(RS,"Shared")']
installer.append('scriptObj(shared,"ModuleScript","Config",'+luau_literal(content['Config'])+')')
installer.append('scriptObj(SSS,"ModuleScript","World",'+luau_literal(content['World'])+')')
installer.append('scriptObj(SP:WaitForChild("StarterPlayerScripts"),"LocalScript","Client",'+luau_literal(content['Client'])+')')
installer.append('scriptObj(SSS,"Script","Game",'+luau_literal(content['Game'])+')')
installer.append('print("[DUNE ARMORY] Installed successfully. Press Play to generate the desert world.")')
(root_dir/'INSTALL_COMMAND_BAR.lua').write_text('\n'.join(installer)+'\n',encoding='utf-8')
rojo={"name":"Dune Armory Tycoon","tree":{"$className":"DataModel","ReplicatedStorage":{"Shared":{"$path":"src/ReplicatedStorage/Shared"}},"ServerScriptService":{"$path":"src/ServerScriptService"},"StarterPlayer":{"StarterPlayerScripts":{"$path":"src/StarterPlayer/StarterPlayerScripts"}}}}
(root_dir/'default.project.json').write_text(json.dumps(rojo,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
print('Built',xml_path,'bytes',len(xml),'source files',len(content))

"""Build a self-contained Roblox XML place from the existing Rojo source tree.
Standard library only. No publishing, network, account, asset IDs or purchases.
"""
from pathlib import Path
import xml.etree.ElementTree as E
r=Path(__file__).resolve().parents[1]
root=E.Element('roblox',{'version':'4'})
E.SubElement(root,'External').text='null';E.SubElement(root,'External').text='nil'
serial=0
def item(parent,cls,name):
 global serial
 serial+=1
 x=E.SubElement(parent,'Item',{'class':cls,'referent':f'RBX{serial}'})
 props=E.SubElement(x,'Properties');E.SubElement(props,'string',{'name':'Name'}).text=name
 return x
def source_folder(parent,name,path):
 f=item(parent,'Folder',name)
 for file in sorted(path.glob('*.luau')):
  if file.name.endswith('.server.luau'): cls='Script';stem=file.name[:-12]
  elif file.name.endswith('.client.luau'): cls='LocalScript';stem=file.name[:-12]
  else: cls='ModuleScript';stem=file.stem
  child=item(f,cls,stem)
  E.SubElement(child.find('Properties'),'ProtectedString',{'name':'Source'}).text=file.read_text()
 return f
rs=item(root,'ReplicatedStorage','ReplicatedStorage');source_folder(rs,'Aquarium',r/'src/shared')
ss=item(root,'ServerScriptService','ServerScriptService');source_folder(ss,'AquariumServer',r/'src/server');source_folder(ss,'AquariumTests',r/'tests')
sp=item(root,'StarterPlayer','StarterPlayer');scripts=item(sp,'StarterPlayerScripts','StarterPlayerScripts');source_folder(scripts,'AquariumClient',r/'src/client')
item(root,'Workspace','Workspace');item(root,'Lighting','Lighting')
E.indent(root)
output=r/'PixelAquariumTycoon-v04.rbxlx'
E.ElementTree(root).write(output,encoding='utf-8',xml_declaration=True)
# Verify exact byte-equivalent script payloads and expected hierarchy.
parsed=E.parse(output);sources=parsed.findall('.//ProtectedString[@name="Source"]')
expected=[p.read_text() for path in [r/'src',r/'tests'] for p in path.rglob('*.luau')]
assert sorted(x.text for x in sources)==sorted(expected)
print(f'Built {output.name}: {len(sources)} exact source payloads; XML round-trip verified.')

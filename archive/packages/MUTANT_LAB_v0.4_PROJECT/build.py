from pathlib import Path
from lxml import etree
from collections import Counter
import zipfile

BASE = Path('/mnt/data/MUTANT_LAB_v0.3.rbxlx')
DIR = Path('/mnt/data/MUTANT_LAB_v0.4')
OUTPUT = Path('/mnt/data/MUTANT_LAB_v0.4.rbxlx')
ZIP = Path('/mnt/data/MUTANT_LAB_v0.4_PROJECT.zip')
assert BASE.exists()
tree = etree.parse(str(BASE))
scripts = {
    'ML_Config': ('Config.lua','ModuleScript'),
    'ML_GameServer': ('GameServer.server.lua','Script'),
    'ML_GameClient': ('GameClient.client.lua','LocalScript'),
    'ML_WorldBuilder': ('WorldBuilder.lua','ModuleScript'),
}
for name, (source, typ) in scripts.items():
    items=tree.xpath('.//Item[Properties/string[@name="Name"]=$v]',v=name)
    assert len(items)==1, (name,len(items))
    item=items[0]
    assert item.get('class')==typ, (name,item.get('class'))
    node=item.find('./Properties/ProtectedString[@name="Source"]')
    assert node is not None, name
    node.text=(DIR/'src'/source).read_text(encoding='utf-8')
    if typ in ('Script','LocalScript'):
        enabled=item.find('./Properties/bool[@name="Enabled"]')
        if enabled is not None: enabled.text='true'

prompts = [x for x in tree.iter('Item') if x.get('class')=='ProximityPrompt']
assert len(prompts)==35, ('prompts',len(prompts))
for prompt in prompts:
    assert prompt.findtext('./Properties/string[@name="ObjectText"]')
    assert prompt.findtext('./Properties/string[@name="ActionText"]')
assert len(tree.xpath('.//Item[Properties/string[@name="Name"]="MUTANT_LAB_WORLD"]'))==1
assert len(tree.xpath('.//Item[Properties/string[@name="Name"]="START_HERE_SPAWN"]'))==1

tree.write(str(OUTPUT), encoding='utf-8', xml_declaration=True, pretty_print=False)
check = etree.parse(str(OUTPUT))
for name, (source, _) in scripts.items():
    node=check.xpath('.//Item[Properties/string[@name="Name"]=$v]',v=name)[0]
    assert node.findtext('./Properties/ProtectedString[@name="Source"]')==(DIR/'src'/source).read_text(encoding='utf-8')
assert 'studioMode' in check.xpath('.//Item[Properties/string[@name="Name"]="ML_GameServer"]')[0].findtext('./Properties/ProtectedString[@name="Source"]')
assert 'ML_StartupDiagnostics' in check.xpath('.//Item[Properties/string[@name="Name"]="ML_GameClient"]')[0].findtext('./Properties/ProtectedString[@name="Source"]')
with zipfile.ZipFile(ZIP,mode='w',compression=zipfile.ZIP_DEFLATED,compresslevel=9) as z:
    z.write(OUTPUT,OUTPUT.name)
    for filename in ('README_KR.md','CHANGES.md','build.py'):
        z.write(DIR/filename,filename)
    for file in sorted((DIR/'src').glob('*.lua')):
        z.write(file,'src/'+file.name)
with zipfile.ZipFile(ZIP) as z:
    assert z.testzip() is None
    assert OUTPUT.name in z.namelist()
print('Output:', OUTPUT, OUTPUT.stat().st_size)
print('Project:', ZIP, ZIP.stat().st_size)
print('Map parts / interaction prompts:', sum(x.get('class')=='Part' for x in check.iter('Item')),len(prompts))
print('Sources:',list(scripts))

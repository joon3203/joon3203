import subprocess as sp,time,json,os
from pathlib import Path
xd='tools/sys/usr/bin/xdotool'
def x(*args): sp.run([xd,*map(str,args)],check=True,stdout=sp.DEVNULL)
def state():
 for _ in range(60):
  try:return json.loads(Path('game/qa/campaign_live.json').read_text())
  except (ValueError,FileNotFoundError):time.sleep(.05)
 raise RuntimeError('no telemetry')
def key(k):x('key','--clearmodifiers',k)
def shot(n):
 sp.run(['ffmpeg','-nostdin','-y','-f','x11grab','-video_size','1280x720','-i',os.environ['DISPLAY'],'-frames:v','1',f'game/qa/campaign_{n}.png'],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
held=set()
def hold(wanted):
 global held
 for k in held-wanted:x('keyup',k)
 for k in wanted-held:x('keydown',k)
 held=set(wanted)
time.sleep(1)
wid=sp.check_output([xd,'search','--name','MANGUK']).decode().splitlines()[-1]
x('windowfocus',wid)
x('mousemove',410,279);x('click',1)
seen=set();checked=set();portraits=set();last=None;stuck=time.time();start=time.time();next_key=0;next_jump=0
while time.time()-start<950:
 s=state();ph=s['phase'];signature=(s['chapter'],s['step'],ph,s['page'])
 if signature!=last:last=signature;stuck=time.time()
 if time.time()-stuck>55:raise RuntimeError('stuck '+str(s))
 if s['chapter'] not in seen:
  seen.add(s['chapter']);print('CHAPTER',s['chapter'],flush=True)
 if ph=='ending':
  hold(set());shot('v10_ending');print('ENDING',s,flush=True);break
 if ph in ('explore','exit'):
  delta=s['target']-s['x']
  if abs(delta)>65:hold({'Shift_L','d' if delta>0 else 'a'})
  else:
   hold(set())
   if ph=='explore' and s['chapter'] not in checked:
    shot(f'v10_ch{s["chapter"]:02}');checked.add(s['chapter'])
   if time.time()>next_key:key('e');next_key=time.time()+.18
 elif ph=='talk':
  hold(set())
  if s['id'] in ['ch01_002','ch01_007','ch02_005','ch06_007','ch07_003'] and s['id'] not in portraits:
   key('e');time.sleep(.15);shot('portrait_'+s['id']);portraits.add(s['id'])
  if time.time()>next_key:key('e');next_key=time.time()+.16
 elif ph=='choice':
  hold(set());key(str((s['chapter']%3)+1));time.sleep(.12)
 elif ph=='encounter':
  hold({'Shift_L','d'})
  near=any(0<ob-s['x']<115 for ob in [750,1150,1520])
  if near and s['grounded'] and time.time()>next_jump:key('space');next_jump=time.time()+.25
  elif s['hits']>0 and not near and s['grounded'] and time.time()>next_jump:key('q');next_jump=time.time()+.45
 else:hold(set())
 time.sleep(.045)
else:raise RuntimeError('campaign timeout')
assert seen==set(range(1,11)),seen
assert state()['journal']==10,state()
old=state();key('F9');time.sleep(.7);assert state()['phase']=='ending';assert state()['evidence']==old['evidence'];assert state()['decisions']==old['decisions']
x('mousemove',490,423);x('click',1);time.sleep(.4);assert state()['phase']=='book';shot('v10_journal');key('Escape')
Path('game/qa/v10_result.json').write_text(json.dumps({'pass':True,'chapters':sorted(seen),'seconds':round(time.time()-start,1),'test_speed':2,'final':state(),'save_reload':True,'journal':True},ensure_ascii=False,indent=2))
print('ALL TEN CHAPTERS PASS',flush=True)

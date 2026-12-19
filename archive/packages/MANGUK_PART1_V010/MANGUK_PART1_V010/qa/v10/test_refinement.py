exec(open('tools/test_campaign.py').read().split('time.sleep(1)\nwid=')[0])
time.sleep(1)
wid=sp.check_output([xd,'search','--name','MANGUK']).decode().splitlines()[-1];x('windowfocus',wid)
key('F9');time.sleep(.7);assert state()['phase']=='ending'
# Preserve final campaign save, then exercise migration through the real load action.
saves=list(Path.home().glob('.local/share/godot/app_userdata/*/campaign_v09.json'))
save=next(p for p in saves if '0.9' in str(p))
final=save.read_text();data=json.loads(final)
legacy=dict(data);legacy.update(version=1,chapter=0,step=7,x=700)
legacy["evidence"]=["유정현의 승인과 자백","봉쇄된 집의 봉인","불탄 군량 문서"]
save.write_text(json.dumps(legacy,ensure_ascii=False));key('F9');time.sleep(.5)
assert state()['id']=='ch01_007',state()
assert state()['step']!=7,state()
assert state()['evidence']==2,state()
key('F5');time.sleep(.2)
converted=json.loads(save.read_text())
assert converted['evidence']==['유가 봉쇄 보고','서책 반출 전언 · 미확인']
# Normal-speed walk, jump and save position reload.
a=state()['x'];hold({'d'});time.sleep(.65);hold(set());time.sleep(.2);assert state()['x']>a+40
key('space');time.sleep(.2);assert state()['y']<550;time.sleep(.9);assert state()['grounded']
key('F5');time.sleep(.25);before=state();hold({'a'});time.sleep(.6);hold(set());key('F9');time.sleep(.5)
assert abs(state()['x']-before['x'])<5 and state()['id']==before['id']
# Restore completed campaign and check ending/book ownership of input.
save.write_text(final);key('F9');time.sleep(.5)
x('mousemove',490,423);x('click',1);time.sleep(.35);assert state()['phase']=='book';shot('v10_book_normal')
key('Left');time.sleep(.2);key('Escape');time.sleep(.3);assert state()['phase']=='ending'
x('mousemove',800,425);x('click',1);time.sleep(.3);assert state()['phase']=='menu';shot('v10_menu_normal')
# Replay locations through unlocked UI. No direct scene or gameplay state injection.
for chap in [1,3,4,6,7,8,9,10]:
 if state()['phase']!='menu':key('Escape');time.sleep(.2)
 i=chap-1;x('mousemove',450+(i%2)*335,377+(i//2)*48);x('click',1);time.sleep(1.5)
 for _ in range(25):
  if state()['phase']=='explore':break
  key('e');time.sleep(.2)
 assert state()['chapter']==chap,state();shot(f'v10_normal_ch{chap:02}')
# Play chapter 10 through the separate interrogation and inspect its staging.
start=time.time()
while time.time()-start<90:
 s=state()
 if s['id']=='ch10_007' and s['phase']=='talk':
  hold(set());key('e');time.sleep(.6);shot('v10_interrogation');break
 if s['phase']=='explore':
  delta=s['target']-s['x']
  if abs(delta)>65:hold({'Shift_L','d' if delta>0 else 'a'})
  else:hold(set());key('e');time.sleep(.15)
 elif s['phase']=='talk':hold(set());key('e');time.sleep(.2)
 elif s['phase']=='choice':hold(set());key('1');time.sleep(.2)
 else:hold(set())
 time.sleep(.05)
else:raise RuntimeError('interrogation did not start')
x('windowsize',wid,960,540);time.sleep(.5);shot('v10_960x540');x('windowsize',wid,1280,720);time.sleep(.4)
# Recover user's completed QA campaign after destructive replay tests.
save.write_text(final);key('F9');time.sleep(.5);assert state()['phase']=='ending'
Path('game/qa/v10_refinement_checks.json').write_text(json.dumps({'pass':True,'engine_speed':1,'v09_save_migration':True,'walk':True,'jump_land':True,'save_position':True,'journal_close':True,'replay_chapters':[1,3,4,6,7,8,9,10],'resize':'960x540'},indent=2))
print('NORMAL SPEED + MIGRATION PASS',flush=True)

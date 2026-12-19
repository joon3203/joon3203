import os
from playwright.sync_api import sync_playwright
from pathlib import Path
with sync_playwright() as p:
 b=p.chromium.launch(executable_path=os.environ.get('CHROMIUM_PATH'),args=['--no-sandbox'])
 t=b.new_page(viewport={'width':1250,'height':850})
 t.set_default_timeout(5000)
 errors=[];t.on('pageerror',lambda e:errors.append(str(e)))
 t.goto(Path('NOESIS_R_010.html').resolve().as_uri())
 for i in range(4):
  t.locator('#domains button').nth(i).click()
  assert t.evaluate("subjectIndex")==i
  for a in [0,1]:
   for v in [0,1]:
    t.locator('#steps button').nth(a+1).click()
    assert '최소 1개' in t.inner_text('#status')
    t.locator('#steps button').nth(4+v).click()
    assert t.locator('.big').first.inner_text()==('참' if a==v else '거짓')
    t.evaluate('reset()')
 t.locator('#steps button').nth(2).click()
 t.screenshot(path='preview.png')
 for j in range(4):t.select_option('#space',str(j))
 print(t.inner_text('#summary'))
 t.evaluate('copyLeft()');assert '구별할 수 없어' in t.inner_text('#status')
 t.locator('.cell').first.click()
 t.click('#switch');t.frame_locator('#old').locator('#out article').first.wait_for()
 t.click('#switch')
 t.set_viewport_size({'width':390,'height':844})
 assert t.evaluate('document.documentElement.scrollWidth<=390')
 assert not errors, errors
 print('PASS 16 cases, all settings, table edit, legacy R, 390px')
 b.close()

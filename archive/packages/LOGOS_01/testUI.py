from pathlib import Path
import os
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
 b=p.chromium.launch(executable_path=os.getenv('CHROMIUM_PATH'),args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader'])
 t=b.new_page(viewport={'width':1250,'height':960})
 t.set_default_timeout(3500);errors=[];t.on('pageerror',lambda e:errors.append(str(e)))
 t.goto(Path('LOGOS_01.html').resolve().as_uri())
 t.locator('nav button').nth(1).click()
 t.screenshot(path='screen.png')
 for width in [1250,390]:
  t.set_viewport_size({'width':width,'height':830})
  for i in range(9):
   t.locator('nav button').nth(i).click()
   assert t.evaluate('index')==i
   assert t.evaluate('document.documentElement.scrollWidth<=innerWidth'),i
   if i in (3,5):t.locator('#conditions button').first.click();assert t.evaluate('stats.counts[2]')==0
   t.locator('#quick button').first.click()
 t.evaluate('pick(0);apply()')
 assert t.evaluate('custom')
 assert not errors,errors
 print('PASS 9 examples on 1250px / 390px, toggles, fact edits, JSON')

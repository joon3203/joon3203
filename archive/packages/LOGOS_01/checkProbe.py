from playwright.sync_api import sync_playwright
from pathlib import Path
import os
with sync_playwright() as p:
 b=p.chromium.launch(executable_path=os.getenv('CHROMIUM_PATH'),args=['--no-sandbox'])
 t=b.new_page(viewport={'width':390,'height':860})
 t.set_default_timeout(2000)
 t.goto(Path('EIDOS_probe.html').resolve().as_uri())
 for i,answer in enumerate(['통한다','통한다','막힌다']):
  t.locator('nav button').nth(i).click()
  t.locator('footer button').first.click()
  assert t.inner_text('#out').startswith(answer)
  assert t.evaluate('document.documentElement.scrollWidth<=innerWidth')
 t.locator('#cell20').click();t.locator('#cell30').click()
 t.evaluate('reveal()');assert t.inner_text('#out').startswith('통한다')
 print('PASS EIDOS 3 conditions and slot edits')

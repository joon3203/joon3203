"""Drive only the bundled local arena via Playwright's page mouse and keyboard."""
import argparse, json, time
from pathlib import Path
from playwright.sync_api import sync_playwright, Error

ARENA=Path(__file__).resolve().with_name('NEXUS_Arena.html').as_uri()+'#driver'

def connect(browser):
    context=browser.new_context(viewport={'width':1180,'height':920},offline=True)
    page=context.new_page()
    page.goto(ARENA)
    page.locator('canvas').focus()
    page.set_default_timeout(3000)
    return page

def tick(page):
    if page.url!=ARENA:
        raise RuntimeError('NEXUS 창을 벗어나 조작을 중지했습니다.')
    cmd=page.evaluate('driver.plan()')
    if cmd:
        canvas=page.locator('canvas')
        box=canvas.bounding_box()
        if not box: raise RuntimeError('경기장을 찾을 수 없습니다.')
        x=box['x']+cmd['x']*box['width']/1000
        y=box['y']+cmd['y']*box['height']/420
        if not page.evaluate('([x,y])=>document.elementFromPoint(x,y)===canvas',[x,y]):
            canvas.scroll_into_view_if_needed()
            return {'time':0,'paused':False,'ended':False,'seed':-1}
        page.mouse.move(x,y)
        if cmd['key']=='mouse':
            page.mouse.click(x,y,button='right')
        elif cmd['key'] in ('Q','E'):
            canvas.focus()
            page.keyboard.press(cmd['key'].lower())
    return page.evaluate('driver.advance()')

def run(args):
    with sync_playwright() as pw:
        browser=pw.chromium.launch(headless=args.headless,executable_path=args.chromium)
        page=connect(browser)
        try:
            for game in range(args.games):
                if game: page.evaluate('driver.reset()')
                while not page.is_closed():
                    t=time.perf_counter()
                    state=tick(page)
                    if state['ended']: break
                    if state['paused']: time.sleep(.1)
                    elif not args.fast: time.sleep(max(0,.1-(time.perf_counter()-t)))
                if page.is_closed(): return
                result=page.evaluate('driver.summary()')
                print('경기',game+1,result['stats'],flush=True)
                if args.out:
                    args.out.mkdir(parents=True,exist_ok=True)
                    (args.out/f"match-{result['seed']}.json").write_text(json.dumps(result),encoding='utf8')
            if not args.headless:
                print('경기가 끝났습니다. 새 경기를 누르거나 창을 닫으세요.',flush=True)
                while not page.is_closed():
                    page.wait_for_timeout(100)
                    if page.evaluate('!driver.summary().ended'):
                        while not tick(page)['ended']: page.wait_for_timeout(80)
        except Error:
            if not page.is_closed() and browser.is_connected(): raise
        finally: browser.close()

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--games',type=int,default=1)
    p.add_argument('--out',type=Path)
    p.add_argument('--headless',action='store_true')
    p.add_argument('--fast',action='store_true')
    p.add_argument('--chromium')
    args=p.parse_args()
    if args.games<1:p.error('games >= 1')
    run(args)

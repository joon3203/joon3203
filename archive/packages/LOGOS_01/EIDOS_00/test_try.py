import pathlib,sys
from playwright.sync_api import sync_playwright
h=pathlib.Path(__file__).parent;f=next(p for p in(h/'try.html',h.parent/'try.html') if p.exists());out=pathlib.Path(sys.argv[1]);bad=0
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome')
    for g,r in(('A',.1),('B',.9)):
        pg=b.new_page(viewport={'width':375,'height':800});er=[];pg.on('pageerror',lambda e:er.append(str(e)));pg.add_init_script(f'Math.random=()=>{r}');pg.goto(f.as_uri())
        pg.screenshot(path=out/f'try_{g}_0.png',full_page=True);pg.click('.m')
        for q in pg.evaluate('PRE.map(q=>q.a)'):pg.click(f'[data-v="{q}"]')
        for i in range(4):
            assert (pg.locator('svg').count()==1)==(g=='B');pg.screenshot(path=out/f'try_{g}_c{i}.png',full_page=True);pg.click('.m')
        A=pg.evaluate('POST.map(q=>q.a)');A[1]=1
        for i,q in enumerate(A):
            if i==0:pg.screenshot(path=out/f'try_{g}_q.png',full_page=True)
            pg.click(f'[data-v="{q}"]')
        pg.click('#a [data-v="3"]');pg.click('#b [data-v="2"]');pg.click('.m');t=pg.inner_text('main');assert '4문제 중 4개' in t and '8문제 중 7개' in t
        pg.screenshot(path=out/f'try_{g}_end.png',full_page=True);k=pg.input_value('#k');ov=pg.evaluate('document.documentElement.scrollWidth-innerWidth');print(g,k,er,ov);bad+=len(er)+(ov>0)
sys.exit(bool(bad))

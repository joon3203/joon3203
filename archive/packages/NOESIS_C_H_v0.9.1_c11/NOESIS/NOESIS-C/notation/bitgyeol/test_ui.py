import pathlib,sys
from playwright.sync_api import sync_playwright
h=pathlib.Path(__file__).parent;out=pathlib.Path(sys.argv[1]);out.mkdir(exist_ok=True);bad=0
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome')
    for w,ht,th in((1200,850,'light'),(375,800,'dark')):
        g=b.new_page(viewport={'width':w,'height':ht},color_scheme=th,reduced_motion='reduce');err=[]
        g.on('pageerror',lambda e:err.append(str(e)));g.goto((h/'bitgyeol.html').as_uri());n=0
        while True:
            L,S=g.evaluate("JSON.parse(localStorage.getItem('bitgyeol-at'))")
            a=g.evaluate(f"LESSONS[{L}].steps[{S}].q?.a??null")
            if a is not None:
                g.locator(f'#ask [data-v="{a}"]').click();assert '맞습니다' in g.inner_text('#ask')
            g.locator('#top').screenshot(path=out/f'{w}_{L+1}_{S+1}.png');n+=1
            if '내 판' in g.inner_text('#nx'):break
            g.click('#nx')
        # 내 판: 새로 그려서 자라게 하기
        g.click('#clr');bx=g.locator('#my').bounding_box();pt=lambda x,y:(bx['x']+x*bx['width'],bx['y']+y*bx['height'])
        g.locator('#my').scroll_into_view_if_needed();bx=g.locator('#my').bounding_box()
        for i,(x,y) in enumerate(((.5,.15),(.5,.5),(.5,.85))):
            bx=g.locator('#my').bounding_box();g.mouse.click(*pt(x,y));g.fill('#name','ABC'[i])
        lamp=lambda i:g.locator(f'#my [data-x="x{i}"]').click()
        for a,c in((0,1),(1,2)):
            g.click('[data-m=up]');lamp(a);g.click('#join');lamp(c);g.click('#join')
        assert '덜 자란' in g.inner_text('#grown'),g.inner_text('#grown');g.click('#grow');assert '다 자란' in g.inner_text('#grown');assert g.locator('#read li').count()==3
        g.click('[data-m=on]');lamp(0);assert '밝음' in g.locator('#my [data-x=x2]').get_attribute('aria-label')
        g.locator('#why').screenshot(path=out/f'{w}_why.png');g.locator('#mine').screenshot(path=out/f'{w}_mine.png')
        ov=g.evaluate('document.documentElement.scrollWidth-innerWidth');print(w,th,'걸음',n,'오류',err,'넘침',ov);bad+=len(err)+(ov>0)
    b.close()
sys.exit(bool(bad))

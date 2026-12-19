"""화면 자동 점검. 자동 응답기가 세 회차를 끝까지 누른다. 만들어진 기록은 사람 자료가 아니며 저장소에 남기지 않는다.
사용: python3 test_ui.py [스크린샷 폴더]"""
import sys, json, pathlib, tempfile
from playwright.sync_api import sync_playwright
url=(pathlib.Path(__file__).parent/'NOESIS_C_experiment.html').resolve().as_uri(); shots=pathlib.Path(sys.argv[1]) if len(sys.argv)>1 else None
BOT='''async(stopAt)=>{const w=ms=>new Promise(r=>setTimeout(r,ms)),q=s=>[...document.querySelectorAll(s)];let n=0;
for(let i=0;i<40000;i++){await w(4);const S=JSON.parse(localStorage.getItem('noesis-c:bot')||'null');if(stopAt&&S&&S.data.length>=stopAt)return 'stopAt';
 if(q('#dl')[0])return 'end';if(q('#fin')[0]){q('#how')[0].value='자동 점검';q('#fin')[0].click();continue}
 const a=q('[data-a]');if(a.length){if(a[0].disabled){const g=q('.fb button')[0];if(g)g.click();continue}const x=plan('bot',S.cond).sessions.map(shorten)[S.session].blocks[S.block].items[S.trial];document.dispatchEvent(new KeyboardEvent('keydown',{code:x.ans?'KeyF':'KeyJ'}));continue}
 const m=q('[data-n]');if(m.length){const x=plan('bot',S.cond).sessions.map(shorten)[S.session].blocks[S.block].items[S.trial];const g=x.good[0];for(const k of g)q(`[data-n="${k}"]`)[0].click();q('#ok')[0].click();continue}
 const v=q('[data-v]');if(v.length)v[v.length>5?4:v.length-1].click()}return 'timeout'}'''
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome') if pathlib.Path('/usr/bin/google-chrome').exists() else p.chromium.launch()
    c=b.new_context(viewport=dict(width=1000,height=820),accept_downloads=True); g=c.new_page(); errs=[]; g.on('pageerror',lambda e:errs.append(str(e)))
    def go(u=''): g.goto(url+u); g.fill('#id','bot'); g.click('#go')
    def shot(n): shots and g.screenshot(path=str(shots/f'{n}.png'))
    g.goto(url); shot('0_시작'); g.fill('#id','bot'); g.click('#go'); shot('1_안내'); g.click('[data-v]'); g.wait_for_selector('[data-a]:not([disabled])'); shot('2_첫문항')
    assert g.evaluate(BOT,20)=='stopAt'; go(); print('중간에 새로고침한 뒤 이어짐:',g.evaluate("JSON.parse(localStorage.getItem('noesis-c:bot')).data.length"))
    for s in range(3):
        if s: go('?cond=문장'); 
        r=g.evaluate(BOT,0); print(s+1,'회차',r); assert r=='end'
        with g.expect_download() as d: g.click('#dl')
        f=pathlib.Path(tempfile.gettempdir())/f'bot_{s+1}.json'; d.value.save_as(f)
    R=json.loads(f.read_text()); D=R['data']; print('기록',len(D),'정답 아님',sum(not x['correct'] for x in D),'평가',len(R['ratings']),'오류',errs)
    ids=[(x['session'],x['block'],x['trial']) for x in D]; assert len(ids)==len(set(ids)) and not errs and all(x['correct'] for x in D if x['kind']!='choose') and len(R['done'])==3
    m=b.new_context(viewport=dict(width=375,height=740)).new_page(); m.goto(url+'?cond=그림'); m.fill('#id','mob'); m.click('#go')
    for rep in (0,1):
        m.wait_for_selector('[data-v]'); m.click('[data-v]'); m.wait_for_selector('[data-a]:not([disabled])'); shots and m.screenshot(path=str(shots/f'3_휴대폰{rep}.png')); print('가로 넘침',m.evaluate('document.documentElement.scrollWidth-innerWidth'))
        for _ in range(6): m.wait_for_selector('[data-a]:not([disabled])'); m.click('[data-a="1"]')
        for _ in range(2): m.click('[data-v="3"]'); m.wait_for_timeout(50)
    q=b.new_context(viewport=dict(width=1000,height=900)).new_page(); q.goto(url); q.evaluate("localStorage.setItem('noesis-c:x',JSON.stringify({id:'x',role:'시범',cond:'그림',started:'',done:[],session:0,v:'c2',block:6,trial:0,data:[],ratings:[],intro:[],notes:[]}))"); q.fill('#id','x'); q.click('#go'); q.click('[data-v]'); q.wait_for_selector('[data-n]'); q.click('[data-n="0"]'); shots and q.screenshot(path=str(shots/'4_질문.png'),full_page=True)
    # c1 결과 파일을 불러오면 짧은 2회차부터 이어지는가. 응답 없는 직감 문항도 멈추지 않는가.
    old=dict(version='NOESIS-C 0.9.1-c1',id='옛판',role='시범',cond='그림',started='2026-12-01T00:00:00Z',done=['2026-12-01T00:30:00Z'],data=[],ratings=[],intro=[],notes=[])
    k=b.new_context().new_page(); k.goto(url); k.set_input_files('#file',dict(name='o.json',mimeType='application/json',buffer=json.dumps(old).encode())); k.wait_for_function("document.querySelector('#msg').textContent.includes('불러왔다')"); k.click('#go'); k.click('[data-v]'); k.wait_for_selector('[data-a]:not([disabled])')
    print('c1 이어하기:',k.evaluate("(()=>{const S=JSON.parse(localStorage.getItem('noesis-c:옛판'));return [S.v,S.session,shorten(plan('옛판','그림').sessions[1]).blocks.reduce((a,b)=>a+b.items.length,0)]})()"))
    k.evaluate("(()=>{const S=JSON.parse(localStorage.getItem('noesis-c:옛판'));S.block=1;S.trial=0;localStorage.setItem('noesis-c:옛판',JSON.stringify(S))})()"); k.reload(); k.fill('#id','옛판'); k.click('#go'); k.click('[data-v]'); k.wait_for_timeout(5200); k.click('[data-a="1"]'); k.wait_for_timeout(100)
    r=k.evaluate("JSON.parse(localStorage.getItem('noesis-c:옛판')).data.at(-1)"); print('시간 초과 기록:',r['response'],r['correct'],r['response2']); assert r['response'] is None and r['correct']==0
    b.close(); print('통과')

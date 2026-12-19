"""Optional developer smoke test. Requires Playwright and Chromium."""
import os,threading
from pathlib import Path
from playwright.sync_api import sync_playwright
import live

def run():
    root=Path(__file__).resolve().parent
    with live.serve() as s, sync_playwright() as pw:
        thread=threading.Thread(target=s.serve_forever,daemon=True)
        thread.start()
        browser=pw.chromium.launch(executable_path=os.getenv('CHROME_BIN'),args=['--disable-gpu'])
        for url in [(root/'NEXUS_Live.html').as_uri(),s.origin+s.entry]:
            p=browser.new_page(viewport={'width':1220,'height':850})
            p.set_default_timeout(6000)
            def wait(expr):
                for _ in range(60):
                    if p.evaluate(expr): return
                    p.wait_for_timeout(100)
                raise AssertionError((expr,errors,p.inner_text("#note")))
            errors=[]
            p.on('pageerror',lambda e:errors.append(str(e)))
            p.goto(url)
            print(p.inner_text('#engine'),p.evaluate("typeof navigator.mediaDevices.getDisplayMedia"))
            p.click('#demo')
            wait('frame>=6')
            assert len(p.evaluate('tracks'))==3,p.evaluate('tracks')
            p.check('#dots')
            print('sample IDs',p.evaluate('tracks.map(t=>[t.id,t.color])'))
            if os.getenv('SHOT'): p.screenshot(path=os.environ['SHOT'])
            p.click('#stop')
            p.evaluate("""() => {navigator.mediaDevices.getDisplayMedia=async()=>{throw new DOMException('cancel','NotAllowedError')}}""")
            p.click('#start')
            wait("document.getElementById('note').innerText.includes('권한')")
            p.evaluate("""() => {
                navigator.mediaDevices.getDisplayMedia=async()=>{
                    window.src=document.createElement('canvas');src.width=960;src.height=540;
                    window.cx=src.getContext('2d');cx.fillStyle='#ed1728';cx.fillRect(230,220,54,6);
                    window.ss=src.captureStream(15);return ss
                }
            }""")
            p.click('#start')
            wait("document.getElementById('red').innerText==='1'")
            p.evaluate("cx.fillStyle='black';cx.fillRect(0,0,960,540);ss.getTracks()[0].requestFrame();window.pulse=setInterval(()=>{cx.fillRect(0,0,960,540);ss.getTracks()[0].requestFrame()},60)")
            wait("document.getElementById('note').innerText.includes('검은')")
            p.evaluate("clearInterval(pulse)")
            p.click('#stop')
            assert p.evaluate("ss.getTracks()[0].readyState")=='ended'
            p.click('#start')
            wait('frame>=2')
            p.evaluate("ss.getTracks()[0].dispatchEvent(new Event('ended'))")
            wait("mode===''")
            p.evaluate("""() => {navigator.mediaDevices.getDisplayMedia=async()=>{throw new DOMException('unavailable','NotSupportedError')}}""")
            p.click('#start')
            wait("document.getElementById('note').innerText.includes('창 공유')")
            if os.getenv('TEST_CLIP'):
                p.set_input_files('#file',os.environ['TEST_CLIP'])
                wait("mode==='video' && frame>=2 && tracks.some(t=>t.color==='red')")
                p.click('#stop')
                print('PASS recorded video decode')
            p.set_viewport_size({'width':390,'height':844})
            assert p.evaluate('document.body.scrollWidth')<=390
            assert not errors,errors
            print('PASS simulation / denied / captureStream / black / stop / reconnect / ended / mobile')
            p.close()
        browser.close()
        s.shutdown()
if __name__=='__main__': run()

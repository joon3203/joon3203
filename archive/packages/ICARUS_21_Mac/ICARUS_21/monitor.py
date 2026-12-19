"""Private account snapshots and on-device numeric OCR. No trading methods."""
import math, time, subprocess, threading, re, shutil, struct
from broker import BASE,call,SYMBOL

def read_positions(key,account):
    rows=call(BASE+'holdings',key,account=account)['result']['items']
    out=[]
    for item in rows:
        if item['marketCountry']!='US' or item['currency']!='USD': continue
        s=item['symbol']
        if not SYMBOL.fullmatch(s): continue
        qty,avg,price=(float(item[k]) for k in ('quantity','averagePurchasePrice','lastPrice'))
        if not all(math.isfinite(v) and v>=0 for v in (qty,avg,price)): raise ValueError()
        out.append(dict(symbol=s,qty=qty,avg=avg,price=price or None))
    return dict(at=time.time(),status='조회 완료',items=out)

def mark(port,feeds,t):
    if t-port['at']>30 and port['items']:
        return dict(at=port['at'],status='잔고 갱신 지연',items=[])
    items=[]
    for h in port['items']:
        s=h['symbol']
        tick=feeds[s].snapshot()['tick'] if s in feeds else None
        realtime=bool(tick and -.5<=t-tick['ts']<3)
        px=tick['price'] if realtime else h['price']
        pnl=(px-h['avg'])*h['qty'] if px and h['avg'] else None
        items.append(dict(h,price=px,pnl=pnl,live=realtime))
    return dict(port,items=items)

def gate(rows,demo=False,enabled=True):
    if demo or not enabled: return '검증 제외 · '+('합성 시세' if demo else 'Astra 꺼짐')
    n=w=holes=0
    total=dollars=0
    for r in rows:
        if not (r.get('online') or r.get('ai')): continue
        x=r.get('net')
        if x is None: holes+=1;continue
        n+=1
        w+=int(x>0)
        total+=x
        dollars+=x*r['entry']/100
    label=f'완료 {n:,}건 · 순이익 {w:,}건 · 미확인 {holes:,}건'
    if n<1000: return '검증 중 · '+label
    if w*10<9*n or total<=0 or dollars<=0: return '목표 미달 · '+label
    if holes: return '수치 충족 · 누락 영향 검토 필요 · '+label
    return '표본 기준 충족 · 별도 기간 검증 필요 · '+label

ocr_lock=threading.Lock()
def numeric(image):
    if not image.startswith(b'\x89PNG\r\n\x1a\n') or len(image)<24: return None
    w,h=struct.unpack('>II',image[16:24])
    if not (0<w<=1400 and 0<h<=450): return None
    if not ocr_lock.acquire(False): return None
    try:
        result=subprocess.run(['tesseract','stdin','stdout','--psm','7','-l','eng','-c',
            'tessedit_char_whitelist=0123456789.,'],input=image,capture_output=True,timeout=2)
        raw=result.stdout.decode().strip()
        if not result.returncode and re.fullmatch(r'(?:\d{1,6}|\d{1,3},\d{3})(?:\.\d{1,5})?',raw):
            x=float(raw.replace(',',''))
            if x>0: return x
    except (OSError,subprocess.TimeoutExpired): pass
    finally: ocr_lock.release()
    return None

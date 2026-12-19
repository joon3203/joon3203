#!/usr/bin/env python3
"""Author-approved public webtoon import and free motion-comic draft."""
import argparse, asyncio, io, json, re, shutil, subprocess, sys, tempfile
from pathlib import Path
from urllib.parse import urljoin, urlparse, parse_qs
from PIL import Image, ImageOps, ImageChops
TITLE='821588'
BASE=f'https://m.comic.naver.com/challenge/list?titleId={TITLE}'
def natural(p): return [int(x) if x.isdigit() else x.lower() for x in re.split(r'(\d+)',str(p))]
async def fetch(root):
 from playwright.async_api import async_playwright
 async with async_playwright() as pw:
  browser=await pw.chromium.launch(headless=False)
  ctx=await browser.new_context(viewport={'width':900,'height':1000},device_scale_factor=1)
  page=await ctx.new_page(); await page.goto(BASE,wait_until='domcontentloaded'); await page.wait_for_timeout(2000)
  episodes={}; visited=set(); queue=[BASE]
  while queue:
   url=queue.pop(0)
   if url in visited: continue
   visited.add(url)
   if page.url!=url: await page.goto(url,wait_until='domcontentloaded'); await page.wait_for_timeout(800)
   links=await page.locator('a[href]').evaluate_all('(a)=>a.map(x=>({href:x.href,title:x.innerText.trim()}))')
   for a in links:
    u=urlparse(a['href']); q=parse_qs(u.query)
    if q.get('titleId')!=[TITLE]: continue
    if '/challenge/detail' in u.path and q.get('no',["0"])[0].isdigit(): episodes[int(q['no'][0])]=a
    if '/challenge/list' in u.path and 'page' in q and a['href'] not in visited: queue.append(a['href'])
  if not episodes: raise RuntimeError('회차 목록을 읽지 못했습니다. 원본 이미지 폴더를 사용하세요.')
  (root/'episodes.json').write_text(json.dumps(episodes,ensure_ascii=False,indent=2),encoding='utf-8')
  for no,a in sorted(episodes.items()):
   dest=root/'originals'/f'{no:03d}'; dest.mkdir(parents=True,exist_ok=True)
   print('회차',no,a['title'],flush=True)
   try:
    response=await page.goto(a['href'],wait_until='domcontentloaded'); await page.wait_for_timeout(1200)
    if response and response.status>=400: raise RuntimeError(f'HTTP {response.status}')
    # Scroll only the ordinary public reader, to load lazy images.
    for _ in range(300):
     bottom=await page.evaluate('''()=>{window.scrollBy(0,Math.max(500,innerHeight-100));return scrollY+innerHeight>=document.documentElement.scrollHeight-5}''')
     await page.wait_for_timeout(90)
     if bottom: break
    imgs=await page.locator('.wt_viewer img, .viewer img, #toonLayer img, .comic_view img, .webtoon_view img, img[src*="webtoon-phinf"], img[src*="image-comic.pstatic.net"] ').evaluate_all('''xs=>xs.map(x=>({url:x.currentSrc||x.src,w:x.naturalWidth,h:x.naturalHeight})).filter(x=>x.w>=300&&x.h>=250)''')
    urls=list(dict.fromkeys(x['url'] for x in imgs if x['url'].startswith('https://') and 'pstatic.net' in urlparse(x['url']).netloc))
    if not urls: raise RuntimeError('원고 이미지 없음')
    for i,url in enumerate(urls,1):
     res=await ctx.request.get(url,headers={'Referer':page.url})
     if not res.ok: raise RuntimeError(f'이미지 HTTP {res.status}')
     im=Image.open(io.BytesIO(await res.body())).convert('RGB'); im.save(dest/f'{i:03d}.png')
   except Exception as e: print(f'회차 {no} 수집 실패: {e}',file=sys.stderr)
  await browser.close()
def split(im):
 # White gutters are candidates, not semantic panel detection. Keep content in bounded strips.
 im=im.convert('RGB'); w,h=im.size; small=im.resize((min(w,100),h)).convert('L'); px=small.load(); sw=small.width
 blanks=[sum(px[x,y]>=245 for x in range(sw))/sw>=.98 for y in range(h)]
 cuts=[0]; y=0
 while y<h:
  if not blanks[y]: y+=1; continue
  z=y
  while z<h and blanks[z]: z+=1
  if z-y>=max(14,w//45) and (y+z)//2-cuts[-1]>=w*.35: cuts.append((y+z)//2)
  y=z
 cuts.append(h)
 for a,b in zip(cuts,cuts[1:]):
  if b-a<20: continue
  # Limit very tall strips so details remain readable at 1080p.
  n=max(1,(b-a+int(w*1.5)-1)//int(w*1.5))
  for k in range(n):
   crop=im.crop((0,a+(b-a)*k//n,w,a+(b-a)*(k+1)//n)); gray=crop.convert('L'); hist=gray.histogram()
   if sum(hist[:242]) < crop.width*crop.height*.002: continue
   yield crop

def frame(im, out):
 bg=ImageOps.fit(im,(1920,1080)).filter(__import__('PIL.ImageFilter',fromlist=['GaussianBlur']).GaussianBlur(28)); bg=Image.blend(bg,Image.new('RGB',bg.size,(15,18,28)),.62)
 fg=ImageOps.contain(im,(1810,1000)); bg.paste(fg,((1920-fg.width)//2,(1080-fg.height)//2)); bg.save(out)
def run(cmd): subprocess.run(cmd,check=True,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
def render(root,seconds):
 if not shutil.which('ffmpeg'): raise RuntimeError('ffmpeg 설치 필요: brew install ffmpeg')
 source=root/'originals'; out=root/'videos'; out.mkdir(exist_ok=True)
 if not source.exists(): raise RuntimeError('originals 폴더에 회차별 원본 이미지가 필요합니다.')
 for ep in sorted((p for p in source.iterdir() if p.is_dir()),key=natural):
  imgs=sorted((p for p in ep.iterdir() if p.suffix.lower() in ('.png','.jpg','.jpeg','.webp')),key=natural)
  if not imgs: continue
  print('영상 제작:',ep.name,flush=True)
  with tempfile.TemporaryDirectory() as d:
   tmp=Path(d); clips=[]
   for image in imgs:
    with Image.open(image) as im:
     for panel in split(im):
      i=len(clips); pic=tmp/f'{i:04d}.png'; clip=tmp/f'{i:04d}.mp4'; frame(panel,pic)
      count=round(seconds*24)
      vf=f"scale=3840:2160,zoompan=z='1+0.035*on/{max(1,count-1)}':x='iw/2-iw/zoom/2':y='ih/2-ih/zoom/2':d={count}:s=1920x1080:fps=24,format=yuv420p"
      run(['ffmpeg','-v','error','-y','-i',str(pic),'-vf',vf,'-frames:v',str(count),'-c:v','libx264','-preset','veryfast','-crf','20',str(clip)]); clips.append(clip)
   if not clips: continue
   manifest=tmp/'concat.txt'; manifest.write_text('\n'.join(f"file '{p.as_posix()}'" for p in clips))
   run(['ffmpeg','-v','error','-y','-f','concat','-safe','0','-i',str(manifest),'-c','copy','-movflags','+faststart',str(out/f'{ep.name}.mp4')])
   print('완료:',out/f'{ep.name}.mp4',flush=True)
if __name__=='__main__':
 p=argparse.ArgumentParser(); p.add_argument('mode',choices=['fetch','render','all']); p.add_argument('--root',type=Path,default=Path('woncham_project')); p.add_argument('--seconds',type=float,default=4); a=p.parse_args(); a.root.mkdir(parents=True,exist_ok=True)
 if a.seconds<=0: p.error('--seconds must be positive')
 if a.mode in ('fetch','all'): asyncio.run(fetch(a.root))
 if a.mode in ('render','all'): render(a.root,a.seconds)

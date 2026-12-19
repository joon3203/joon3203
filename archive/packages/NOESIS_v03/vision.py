"""Run python3 vision.py with Pillow. Writes PNG, labels.csv and pairs.csv.
Fixed-coordinate hand-coded detector. No model training. Label filenames
must be withheld from future vision models. Coordinates are in pixels.
"""
import csv,itertools,math,os
from PIL import Image,ImageDraw,ImageFont
os.makedirs('stimuli',exist_ok=True)
edges=['DE','AB','BD','AC','CD']
coords=dict(A=(180,45),B=(75,165),C=(285,165),D=(180,285),E=(180,405))
def pos(i,shift,t,s=0):
    a,b=edges[i]
    x,y=coords[a];u,v=coords[b]
    l=math.hypot(u-x,v-y)
    return (round(x+shift+(t*(u-x)-s*(v-y))/l),round(y+(t*(v-y)+s*(u-x))/l))
def length(i):
    return math.dist(*(coords[k] for k in edges[i]))
def render(w,shift):
    im=Image.new('RGB',(360,450),'white')
    d=ImageDraw.Draw(im)
    for i in range(5):
        p=lambda t,s=0:pos(i,shift,t if (w>>i)&1 else length(i)-t,s)
        d.line([p(22),p(length(i)-24)],fill='#193b50',width=4)
        d.polygon([p(length(i)-22),p(length(i)-42,-10),p(length(i)-42,10)],fill='#193b50')
    for k,(x,y) in coords.items():
        x+=shift
        d.ellipse((x-21,y-21,x+21,y+21),fill='#eff5f6',outline='#193b50',width=2)
        d.text((x,y),k,anchor='mm',font=ImageFont.truetype('DejaVuSans.ttf',22),fill='#193b50')
    return im
def detect(im,align=False):
    # Optional translation estimate from foreground bounding box.
    pix=im.convert('L').point(lambda z:255 if z<150 else 0)
    x,_,u,_=pix.getbbox()
    shift=(x+u-1)//2-180 if align else 0
    def score(i,t):
        return sum(pix.getpixel(pos(i,shift,t+j,s))>0 for j in range(-3,4) for s in range(-9,10))
    return sum((score(i,length(i)-36)>score(i,36))<<i for i in range(5))
def gold(w):
    arcs=[e if w>>i&1 else e[::-1] for i,e in enumerate(edges)]
    for b in itertools.product(range(2),repeat=3):
        m=dict(zip('ABCDE',(1,*b,0)))
        if all(m[x]<=m[y] for x,y in arcs):return 0
    return 1
def answer(w):
    return int(bool(w&1 and (w&6==6 or w&24==24)))
pairs=[(w,w^(1<<i),i) for i in range(5) for w in range(32) if not w>>i&1]
with open('labels.csv','w',newline='') as f,open('pairs.csv','w',newline='') as g:
    a,b=csv.writer(f),csv.writer(g)
    a.writerow(['file','shift','bits','gold','fixed_bits','aligned_bits'])
    b.writerow(['left','right','edge','answer_changes'])
    for shift in [0,24,-24]:
        fn=lambda w:f'stimuli/{shift}_{w:02}.png'
        y=[gold(w) for w in range(32)]
        D=[[],[]]
        for w in range(32):
            assert answer(w)==y[w]
            render(w,shift).save(fn(w))
            with Image.open(fn(w)) as im:
                for j in range(2):D[j].append(detect(im,j))
            a.writerow([fn(w),shift,w,y[w],D[0][-1],D[1][-1]])
        for x,z,i in pairs:b.writerow([fn(x),fn(z),edges[i],int(y[x]!=y[z])])
        for name,r in [('always no',[0]*32),('fixed',D[0]),('aligned',D[1])]:
            ok=[answer(v)==y[w] for w,v in enumerate(r)]
            print(shift,name,'images',sum(ok),'both on changed / unchanged',
                  [sum(ok[x] and ok[z] for x,z,i in pairs if (y[x]!=y[z])==t) for t in (True,False)],'directions',sum(5-(v^w).bit_count() for w,v in enumerate(r)))
print('changed by edge',[sum(gold(x)!=gold(z) for x,z,j in pairs if i==j) for i in range(5)])

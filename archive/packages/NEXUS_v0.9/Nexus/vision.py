"""Offline footage only. Detect colored bar segments, not champion identities."""
import argparse,json
from pathlib import Path
import cv2
import numpy as np

def detect(bgr):
    h,w=bgr.shape[:2]
    scale=w/1920
    hue,s,v=cv2.split(cv2.cvtColor(bgr,cv2.COLOR_BGR2HSV))
    valid=(s>=95)&(v>=85)
    result=[]
    for label,color in [('red',(hue<11)|(hue>169)),('green',(hue>=36)&(hue<88)),
                        ('blue',(hue>=88)&(hue<=127))]:
        mask=(valid&color).astype('uint8')
        mask[int(h*.85):]=0
        kernel=np.ones((1,max(2,round(5*scale))),np.uint8)
        mask=cv2.morphologyEx(mask,cv2.MORPH_CLOSE,kernel)
        mask=cv2.morphologyEx(mask,cv2.MORPH_OPEN,np.ones((2,max(5,round(13*scale))),np.uint8))
        stats=cv2.connectedComponentsWithStats(mask)[2]
        for x,y,b,d,area in stats[1:].tolist():
            if 18*scale<=b<=165*scale and 2<=d<=max(4,15*scale) and b>=4*d and area>=.58*b*d:
                result.append(dict(color=label,box=[x,y,b,d]))
    return result

class Tracker:
    def __init__(self):
        self.prev=[]
        self.uid=0
    def update(self,dets,radius):
        old=self.prev.copy()
        for item in dets:
            x,y=item['box'][:2]
            dist,idx=min((((x-a['box'][0])**2+(y-a['box'][1])**2,k)
                          for k,a in enumerate(old) if a['color']==item['color']),default=(float('inf'),-1))
            if dist<=radius**2:
                a=old.pop(idx)
                item['id']=a['id']
                item['delta']=[x-a['box'][0],y-a['box'][1]]
            else:
                self.uid+=1
                item.update(id=self.uid,delta=None)
        self.prev=dets
        return dets

def evaluate(rows,labels):
    tp=fp=fn=0
    for key,truth in labels.items():
        preds=list(rows[int(key)]['bars'])
        for obj in truth:
            x,y,w,h=obj['box']
            def iou(p):
                a,b,c,d=p['box']
                inter=max(0,min(x+w,a+c)-max(x,a))*max(0,min(y+h,b+d)-max(y,b))
                return inter/(w*h+c*d-inter) if p['color']==obj['color'] else 0
            best=max(preds,key=iou,default=None)
            if best and iou(best)>=.5:
                preds.remove(best)
                tp+=1
            else: fn+=1
        fp+=len(preds)
    return dict(tp=tp,fp=fp,fn=fn,precision=tp/max(1,tp+fp),recall=tp/max(1,tp+fn))

def analyze(source,out,limit=300,labels=None):
    path=Path(source)
    if not path.is_file(): raise FileNotFoundError(source)
    out=Path(out)
    out.mkdir(exist_ok=True,parents=True)
    cap=cv2.VideoCapture(str(path))
    tracker=Tracker()
    rows=[]
    try:
        for i in range(limit):
            ok,img=cap.read()
            if not ok: break
            bars=tracker.update(detect(img),img.shape[1]*.04)
            rows.append(dict(frame=i,bars=bars))
            if i%30==0:
                for item in bars:
                    x,y,w,h=item['box']
                    cv2.rectangle(img,(x-2,y-2),(x+w+2,y+h+2),(0,245,255),1)
                    cv2.putText(img,str(item['id']),(x,y-5),0,.45,(0,245,255),1)
                if not cv2.imwrite(str(out/f'{i:05d}.jpg'),img): raise IOError(out)
            if path.suffix.lower() in ('.png','.jpg','.jpeg','.webp'): break
    finally: cap.release()
    if not rows: raise ValueError('No decodable frames')
    report=dict(frames=rows)
    if labels: report['metrics']=evaluate(rows,json.loads(Path(labels).read_text()))
    (out/'tracks.json').write_text(json.dumps(report,indent=2))
    print(len(rows),'frames',sum(len(r['bars']) for r in rows),'candidates',report.get('metrics',''))
    return report

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('source')
    p.add_argument('--out',default='analysis')
    p.add_argument('--limit',type=int,default=300)
    p.add_argument('--labels')
    analyze(**vars(p.parse_args()))

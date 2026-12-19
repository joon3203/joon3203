"""Sensitivity of cross-hand EVA positional prediction to multi-code units."""
from pathlib import Path
import argparse, hashlib, json, re
from h04_position import gather, evaluate

COMBINATIONS = {'literal': (),
                'connected': ('ch','sh','cth','ckh','cph','cfh'),
                'extended': ('ch','sh','cth','ckh','cph','cfh',
                             'in','iin','iiin','ee','eee','eeee')}

def group(w, combos):
    priority=sorted(combos,key=lambda t:(-len(t),t))
    out=[]
    i=0
    while i < len(w):
        t=next((x for x in priority if w.startswith(x,i)),w[i])
        out.append(t)
        i+=len(t)
    return tuple(out)

def run(path):
    raw=path.read_bytes()
    base=list(gather(raw,True))
    out={'source_sha256':hashlib.sha256(raw).hexdigest(),'candidate_words':len(base),
         'matched_words':0,'arms':{}}
    rows={m:[] for m in COMBINATIONS}
    for f,h,s,r,w in base:
        encoded={m:group(w,c) for m,c in COMBINATIONS.items()}
        if not all(3<=len(e)<=10 for e in encoded.values()):continue
        out['matched_words']+=1
        for m,e in encoded.items(): rows[m].append((f,h,s,r,e))
    for m,c in COMBINATIONS.items():
        fits={hand:evaluate(rows[m],hand,26+len(c)) for hand in '12345'}
        for b in fits.values():
            b['bits_per_word_gain']=b['bits_per_char_gain']*b['test_chars']/b['test_words'] if b['test_words'] else None
        out['arms'][m]={'alphabet_size':26+len(c),'multi_units':c,'hands':fits,
                        'primary_1_to_3_pass':all(fits[i]['eligible'] and fits[i]['bits_per_char_gain']>=.1 for i in '123')}
    return out

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('zl',type=Path);p.add_argument('it',type=Path);p.add_argument('out',type=Path)
    a=p.parse_args()
    d={'ZL3b':run(a.zl),'IT2a':run(a.it),
       'plan_sha256':hashlib.sha256((Path(__file__).parent/'reports/H04_SEGMENTATION_PLAN.md').read_bytes()).hexdigest()}
    a.out.write_text(json.dumps(d,indent=2)+'\n')

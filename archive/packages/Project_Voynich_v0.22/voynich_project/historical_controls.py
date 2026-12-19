"""Compare historical prose to the locked ZL line mask; needs lxml for HTML."""
from collections import Counter
from functools import lru_cache
from pathlib import Path
from statistics import mean
import argparse, hashlib, json, random, re, unicodedata
from lxml import html
from h03_structure import read_paragraphs, get_design
from voynich import near, split_name

close=lru_cache(maxsize=240000)(near)

def words(s):
    s=unicodedata.normalize('NFKD',s.casefold().replace('æ','ae').replace('œ','oe'))
    return re.findall('[a-z]+',''.join(c for c in s if not unicodedata.combining(c)))

def extract(path, edition):
    raw=path.read_bytes()
    doc=html.fromstring(raw.decode('utf-8',errors='strict'))
    if edition=='it':
        root,=doc.xpath('//*[contains(concat(" ",normalize-space(@class)," ")," prp-pages-output ")]')
        bad=root.xpath('.//style|.//script|.//sup|.//span[contains(concat(" ",normalize-space(@class)," ")," ws-noexport ")]')
        for el in bad:
            if el.getparent() is not None:
                el.drop_tree()
        nodes=[el for el in root.xpath('.//p') if not el.xpath('ancestor::div[contains(@class,"smaller-block")]')]
        texts=[el.text_content() for el in nodes]
    else:
        nodes=doc.xpath('//p')
        texts=[el.text_content() for el in nodes if re.match(r'^\s*\d+\.',el.text_content())]
    return [w for s in texts if len(w:=words(s))>=3],hashlib.sha256(raw).hexdigest()

def fill(template, entries):
    ptr=0; filled=[]
    for row in template:
        w=[]; ids=[]
        for old in row:
            if old is None: w.append(None); ids.append(None)
            else:
                token,para=entries[ptr]
                w.append(token);ids.append(para);ptr+=1
        filled.append((w,ids))
    assert ptr==len(entries)
    return filled

def assay(rows, seed, honor_paragraphs=False):
    design=[]
    for w,ids in rows:
        _,groups,edges,_=get_design(w)
        if honor_paragraphs:
            # Allow swaps only within the same original prose paragraph as
            # well as the same half; assess edges touching a movable slot.
            para_groups=[]
            for g in groups:
                ix={}
                for i in g: ix.setdefault(ids[i],[]).append(i)
                para_groups.extend(gg for gg in ix.values() if len({w[i] for i in gg})>1)
            groups=para_groups
            active={i for g in groups for i in g}
            edges=[i for i in edges if ids[i]==ids[i+1] and (i in active or i+1 in active)]
        if edges: design.append((w,[(g,[w[i] for i in g]) for g in groups],edges))
    n=sum(len(e) for _,_,e in design)
    def score(w,edges):
        return sum(close(w[i],w[i+1]) for i in edges)
    obs=sum(score(w,e) for w,_,e in design)
    rng=random.Random(seed)
    totals=[]
    for _ in range(999):
        total=0
        for w,groups,edges in design:
            z=w[:]
            for group,vals in groups:
                u=vals[:];rng.shuffle(u)
                for i,t in zip(group,u): z[i]=t
            total+=score(z,edges)
        totals.append(total)
    return {'edges':n,'observed_rate':obs/n,'null_rate':mean(totals)/n,
            'delta':(obs-mean(totals))/n,'p':(1+sum(v>=obs for v in totals))/1000}

def run(zl, files):
    raw=zl.read_bytes()
    rows=[r[-1] for r in read_paragraphs(raw.decode('utf-8-sig'))[0]
          if split_name(r[0])=='holdout' and get_design(r[-1])[2]]
    template=random.Random(5331).sample(rows,192)
    needed=sum(t is not None for w in template for t in w)
    report={'mask_source':hashlib.sha256(raw).hexdigest(),
            'mask_tokens':needed,'mask_slots':sum(map(len,template)), 'mask_lines':len(template),
            'plan_sha256':hashlib.sha256((Path(__file__).parent/'reports/H03_HISTORICAL_PLAN.md').read_bytes()).hexdigest(),
            'zl_sample':assay([(w,[]) for w in template],9011), 'controls':{}}
    for edition, paths in files.items():
        para=[]; sources=[]
        for f in paths:
            p,d=extract(f,edition); para+=p; sources.append({'filename':f.name,'sha256':d,'paragraphs':len(p),'tokens':sum(map(len,p))})
        stream=[(w,i) for i,p in enumerate(para) for w in p]
        blocks=[]
        for i in range(min(3,len(stream)//needed)):
            filled=fill(template,stream[i*needed:(i+1)*needed])
            blocks.append({'main':assay(filled,9011+i),'paragraph':assay(filled,9011+i,True)})
        report['controls'][edition]={'sources':sources,'blocks':blocks}
    return report

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('zl',type=Path);p.add_argument('out',type=Path)
    p.add_argument('--it',nargs='+',required=True,type=Path)
    p.add_argument('--la',nargs='+',required=True,type=Path)
    a=p.parse_args();a.out.write_text(json.dumps(run(a.zl,{'it':a.it,'la':a.la}),indent=2)+'\n')

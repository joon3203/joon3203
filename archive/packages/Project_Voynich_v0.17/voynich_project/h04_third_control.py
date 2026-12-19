"""Add an edition-aware third prose control."""
import argparse,hashlib,json,re
from pathlib import Path
from lxml import html
from historical_controls import words
from h04_second_split import run

ROMAN='I II III IV V VI VII VIII IX X XI XII XIII XIV XV XVI XVII XVIII XIX XX XXI XXII XXIII XXIV XXV XXVI XXVII XXVIII XXIX XXX XXXI XXXII XXXIII XXXIV'.split()

def extract(path):
    b=path.read_bytes()
    doc=html.fromstring(b.decode('utf-8-sig'))
    body,=doc.xpath('//body')
    found=[]; train=[]; test=[]; n=0
    for node in body:
        if node.tag in ('h2','p'):
            for tag in node.xpath('.//sup|.//span[contains(concat(" ",normalize-space(@class)," ")," pagenum ")]'):tag.drop_tree()
        if node.tag=='h2':
            title=' '.join(node.text_content().split())
            m=re.search(r'\bCHAPTER ([IVX]+)\b',title)
            if m:
                found.append(m.group(1));n=len(found)
            else:n=0
        elif node.tag=='p' and n and not node.get('class'):
            w=words(node.text_content())
            if len(w)>=3:(test if n<=7 else train).extend(w)
    if found!=ROMAN or min(len(train),len(test))<1000:
        raise ValueError((found,len(train),len(test)))
    return (train,test),hashlib.sha256(b).hexdigest()

if __name__=='__main__':
    p=argparse.ArgumentParser()
    for k in ('zl','it','hist','eng','out'): p.add_argument(k,type=Path)
    a=p.parse_args()
    en,hsh=extract(a.eng)
    out=run(a.zl,a.it,a.hist,en,hsh)
    out['english_train_words'],out['english_test_words']=map(len,en)
    out['plan_sha256']=hashlib.sha256((Path(__file__).parent/'reports/H04_THIRD_CONTROL_PLAN.md').read_bytes()).hexdigest()
    a.out.write_text(json.dumps(out,indent=2)+'\n')

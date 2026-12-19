"""Structural-context adjacency stress test (standard library only)."""
from collections import Counter, defaultdict
from functools import lru_cache
from pathlib import Path
from statistics import mean
import argparse, hashlib, json, random, re
from voynich import tokenize, near, split_name

def read_paragraphs(text, mode='drop'):
    audit=Counter()
    result=[]; pending=None; page=None; meta={}
    for raw in text.splitlines():
        p=re.match(r'^<(f[^.,>]+)>\s*(.*)',raw)
        if p:
            if pending is not None:
                audit['abandoned_lines']+=len(pending)
            pending=None;page=p[1]
            meta=dict(re.findall(r'\$([A-Z])=([^\s>]+)',p[2]))
            continue
        m=re.match(r'^<(f[^.,>]+)\.([^,>]+),([^>]+)>\s*(.*)',raw)
        if not m: continue
        pid,loc,typ,body=m.groups()
        if pid!=page: raise ValueError('Locus without matching page')
        if raw.rstrip().endswith('/'): raise ValueError('Wrapped locus unsupported')
        body=re.sub(r'<![^>]*>','',body)
        for k,val in re.findall(r'<@([A-Z])=([^>])>',body):
            meta[k]=val; audit['text_tag_'+k]+=1
        if len(typ)<3 or typ[1]!='P': continue
        audit['P_loci']+=1
        start='<%>' in body; end='<\x24>' in body
        if start:
            audit['starts']+=1
            if pending is not None:
                audit['abandoned_lines']+=len(pending)
            pending=[]
        if typ[1:3]=='Pt':
            audit['excluded_titles']+=1
        elif pending is not None:
            cleaned=re.sub(r'<@[^>]+>','',body).replace('<~>','<->')
            group=[meta.get(x,'?').replace('@','?') for x in 'QHIL']
            pending.append((pid,loc,*group,tokenize(cleaned,mode)))
        else:
            audit['outside_paragraph_lines']+=1
        if end:
            audit['ends']+=1
            if pending:
                audit['complete_paragraphs']+=1
                for i,row in enumerate(pending):
                    kind='single' if len(pending)==1 else 'first' if i==0 else 'last' if i==len(pending)-1 else 'middle'
                    result.append((*row[:-1],kind,row[-1]))
            elif pending is None:
                audit['orphan_ends']+=1
            pending=None
    if pending is not None: audit['abandoned_lines']+=len(pending)
    return result,dict(audit)

def get_design(tokens):
    n=len(tokens)
    inside=[i for i in range(1,n-1) if tokens[i]]
    groups=[[i for i in inside if (2*i<n-1)==left] for left in (True,False)]
    groups=[g for g in groups if len({tokens[i] for i in g})>1]
    movable={i for g in groups for i in g}
    base=[i for i in range(n-1) if tokens[i] and tokens[i+1]]
    edges=[i for i in base if i in movable or i+1 in movable]
    return inside,groups,edges,len(base)

def run(rows,trials=999,seed=1408):
    eligible=[]; base_edges=0
    stats=defaultdict(lambda:[0,0])
    for page,loc,quire,hand,section,language,role,w in rows:
        inside,groups,edges,n=get_design(w)
        base_edges+=n
        if not edges: continue
        folio=re.match(r'^f\d+',page)
        groupset=(('folio',folio[0] if folio else page),('quire',quire),('hand',hand),('section',section),('role',role))
        eligible.append((w,inside,groups,edges,groupset))
    n=sum(len(r[3]) for r in eligible)
    if not n: return {'base_edges':base_edges,'tested_edges':0}
    close=lru_cache(maxsize=240000)(near)
    def score(w,e): return sum(close(w[i],w[i+1]) for i in e)
    actual=0
    for w,_,_,edges,gs in eligible:
        a=score(w,edges);actual+=a
        for g in gs: stats[g][0]+=a;stats[g][1]+=len(edges)
    out={'matched_lines':len(rows),'randomizable_lines':len(eligible),'base_edges':base_edges,'tested_edges':n,
         'coverage':n/base_edges,'observed':actual,'observed_rate':actual/n,'trials':trials,'seed':seed}
    for idx,name in enumerate(('endpoint_only_same_edges','position_restricted')):
        r=random.Random(seed+idx);sim=[];by_line=[0]*len(eligible)
        pool=[[(pos,[w[i] for i in pos]) for pos in ([inside] if idx==0 else groups)]
              for w,inside,groups,edges,gs in eligible]
        for _ in range(trials):
            total=0
            for j,(w,_,_,edges,_) in enumerate(eligible):
                z=w[:]
                for pos,base in pool[j]:
                    vals=base[:];r.shuffle(vals)
                    for pos_i,word in zip(pos,vals): z[pos_i]=word
                ns=score(z,edges); total+=ns
                if idx==1: by_line[j]+=ns
            sim.append(total)
        m=mean(sim)
        out[name]={'null_rate':m/n,'delta':(actual-m)/n,
                   'upper_tail_p':(1+sum(k>=actual for k in sim))/(1+trials),
                   'lower_tail_p':(1+sum(k<=actual for k in sim))/(1+trials)}
        if idx==0: continue
        group_null=defaultdict(float)
        for row,x in zip(eligible,by_line):
            for g in row[-1]: group_null[g]+=x/trials
        out['strata']={}; out['leave_one_out']={}
        for (category,key),(a,count) in sorted(stats.items()):
            if category!='folio':
                out['strata'].setdefault(category,{})[key]={'edges':count,'observed':a,'expected':group_null[category,key],'delta':(a-group_null[category,key])/count}
            if category in ('folio','quire') and n>count and key!='?':
                residual=(actual-a-(m-group_null[category,key]))/(n-count)
                out['leave_one_out'].setdefault(category,{})[key]=residual
    return out

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
    raw=a.source.read_bytes();text=raw.decode('utf-8-sig')
    report={'sha256':hashlib.sha256(raw).hexdigest(),'plan_sha256':hashlib.sha256(Path('reports/H03_STRUCTURE_PLAN.md').read_bytes()).hexdigest(),'format':'https://www.voynich.nu/software/ivtt/IVTFF_format.pdf'}
    for mode in ('drop','split','join'):
        rows,audit=read_paragraphs(text,mode)
        report[mode]=dict(audit=audit,**run([r for r in rows if split_name(r[0])=='holdout']))
    a.output.write_text(json.dumps(report,indent=2)+'\n')

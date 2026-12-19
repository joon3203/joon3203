"""Conservative EVA/IVTFF exploratory analysis. Python 3.10+, standard library."""
import argparse, collections, hashlib, json, math, random, re, urllib.request
from pathlib import Path
from statistics import mean
from dataclasses import dataclass

ROOT = Path(__file__).resolve().parent
SOURCES = {'ZL3b': 'https://www.voynich.nu/data/ZL3b-n.txt',
           'IT2a': 'https://www.voynich.nu/data/IT2a-n.txt'}

@dataclass
class Line:
    page: str
    locus: str
    language: str
    hand: str
    section: str
    tokens: list[str | None]


def tokenize(s, spaces='drop'):
    # Remove only known inline markers. Keep uncertain readings as gaps.
    s = re.sub(r'<![^>]*>|<%>|<\$>', '', s)
    s = s.replace('<->', '.!.' )  # don't bridge drawings in adjacency tests
    s = re.sub(r'\[[^\]]*\]', '!', s)
    s = re.sub(r'\{[^}]*\}', '!', s)
    s = re.sub(r'@\d+;', '!', s)
    s = re.sub(r'\s+', '', s)
    if spaces == 'split': s = s.replace(',', '.')
    elif spaces == 'join': s = s.replace(',', '')
    return [w if re.fullmatch('[a-z]+', w) else None for w in s.split('.')]


def parse(text, spaces='drop'):
    if not re.match(r'#=IVTFF\s+Eva', text.lstrip('\ufeff')):
        raise ValueError('Expected EVA IVTFF header; use ZL3b or IT2a.')
    out = []; metadata = {}; seen = set()
    for raw in text.splitlines():
        page = re.match(r'^<(f[^.,>]+)>\s*(.*)', raw)
        if page:
            metadata[page[1]] = dict(re.findall(r'\$([A-Z])=([^\s>]+)', page[2])); continue
        m = re.match(r'^<(f[^.,>]+)\.([^,>]+),([^>]+)>\s*(.*)', raw)
        if not m or not re.match(r'^.P', m[3]): continue  # running text only
        p, loc, _, body = m.groups()
        key = (p, loc)
        if key in seen: raise ValueError(f'Duplicate locus {key}; use a single-transcriber file.')
        seen.add(key); meta = metadata.get(p, {})
        out.append(Line(p, loc, meta.get('L','?'), meta.get('H','?'), meta.get('I','?'), tokenize(body, spaces)))
    if not out: raise ValueError('No paragraph loci parsed.')
    return out


def split_name(page):
    # Group recto/verso/foldouts by folio number; fixed 80/20 hash assignment.
    key = re.match(r'f\d+', page)
    key = key[0] if key else page
    return 'holdout' if int(hashlib.sha256(('voynich-v1:'+key).encode()).hexdigest(),16) % 5 == 0 else 'train'


def entropy(counts):
    n = sum(counts.values())
    return -sum((v/n)*math.log2(v/n) for v in counts.values()) if n else None


def ratio(a,b): return a/b if b else None


def metrics(lines):
    words = [w for l in lines for w in l.tokens if w is not None]
    counts = collections.Counter(words); chars = collections.Counter(''.join(words))
    prev = collections.Counter(); pairs = collections.Counter()
    for w in words:
        for a,b in zip(w,w[1:]): prev[a]+=1; pairs[a,b]+=1
    total = sum(pairs.values())
    h2 = -sum(n/total*math.log2(n/prev[a]) for (a,b),n in pairs.items()) if total else None
    qwords = [w for w in words if 'q' in w]
    initial = [w for w in words if w.startswith('q')]
    return {'pages':len({l.page for l in lines}), 'lines':len(lines), 'tokens':len(words),
            'excluded_slots':sum(w is None for l in lines for w in l.tokens), 'types':len(counts),
            'mean_word_length':mean(map(len,words)) if words else None,
            'eva_character_entropy':entropy(chars), 'within_word_conditional_entropy':h2,
            'q_words':len(qwords),'q_internal_words':sum('q' in w[1:] for w in qwords),
            'q_initial':len(initial),'qo_initial':sum(w.startswith('qo') for w in words),
            'q_removed_form_seen':sum(w[1:] in counts for w in initial),
            'q_removed_form_rate':ratio(sum(w[1:] in counts for w in initial),len(initial)),
            'top_words':counts.most_common(25)}


def near(a,b):
    if abs(len(a)-len(b))>1: return False
    if len(a)==len(b): return sum(x!=y for x,y in zip(a,b))<=1
    if len(a)>len(b): a,b=b,a
    i=0
    while i<len(a) and a[i]==b[i]: i+=1
    return a[i:]==b[i+1:]


def adjacency(lines, trials, seed):
    # Keep all missing slots fixed, shuffle observed tokens within each line.
    rng=random.Random(seed)
    seqs=[l.tokens for l in lines]
    positions=[[i for i,w in enumerate(s) if w is not None] for s in seqs]
    edges=[[(i,i+1) for i in range(len(s)-1) if s[i] is not None and s[i+1] is not None] for s in seqs]
    from functools import lru_cache
    close=lru_cache(maxsize=200000)(near)
    def count(s,e): return sum(close(s[a],s[b]) for a,b in e)
    actual=sum(count(s,e) for s,e in zip(seqs,edges)); n=sum(map(len,edges))
    simulated=[]
    for _ in range(trials):
        score=0
        for s,p,e in zip(seqs,positions,edges):
            if not e: continue
            ws=[s[i] for i in p]; rng.shuffle(ws); z=s.copy()
            for i,w in zip(p,ws): z[i]=w
            score+=count(z,e)
        simulated.append(score)
    return {'eligible_edges':n,'observed':actual,'null_mean':mean(simulated),
            'upper_tail_p':(1+sum(x>=actual for x in simulated))/(trials+1),
            'lower_tail_p':(1+sum(x<=actual for x in simulated))/(trials+1),
            'trials':trials,'seed':seed}


def main():
    ap=argparse.ArgumentParser(); sub=ap.add_subparsers(dest='command',required=True)
    f=sub.add_parser('fetch'); f.add_argument('source',choices=SOURCES)
    a=sub.add_parser('analyze'); a.add_argument('file',type=Path); a.add_argument('--split',choices=['train','holdout','all'],default='train'); a.add_argument('--spaces',choices=['drop','split','join'],default='drop'); a.add_argument('--trials',type=int,default=199); a.add_argument('--seed',type=int,default=408); a.add_argument('--out',type=Path,required=True)
    args=ap.parse_args()
    if args.command=='fetch':
        dst=ROOT/'data'/f'{args.source}.txt'; dst.parent.mkdir(exist_ok=True)
        with urllib.request.urlopen(SOURCES[args.source],timeout=30) as response: raw=response.read()
        if not raw.startswith(b'#=IVTFF'): raise ValueError('Unexpected download format')
        dst.write_bytes(raw); print(dst, hashlib.sha256(raw).hexdigest()); return
    if args.trials<1: ap.error('--trials must be positive')
    raw=args.file.read_bytes(); lines=parse(raw.decode('utf-8-sig'),args.spaces)
    lines=[l for l in lines if args.split=='all' or split_name(l.page)==args.split]
    if not lines: raise ValueError('Empty split')
    groups={k:metrics([l for l in lines if l.language==k]) for k in sorted({l.language for l in lines})}
    out={'input':str(args.file),'sha256':hashlib.sha256(raw).hexdigest(),'split':args.split,'spaces':args.spaces,'statistics':metrics(lines),'by_currier_language':groups,'adjacency':adjacency(lines,args.trials,args.seed),'limitations':['EVA letters are not necessarily glyphs or phonemes','Uncertain tokens and non-paragraph loci excluded','Permutation only tests within-line local order, not meaning','q-removal overlap is descriptive, not proof of morphology']}
    args.out.parent.mkdir(parents=True,exist_ok=True); args.out.write_text(json.dumps(out,indent=2,ensure_ascii=False)+'\n'); print(args.out)

if __name__=='__main__': main()

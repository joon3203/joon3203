"""Synthetic curricula. Solvers exist ONLY here to create supervised labels.

Inference imports no generator or solver. Evaluation measures exact strings.
"""
import argparse
import hashlib
import json
from pathlib import Path
import random

ROOT = Path(__file__).parent
TASKS = ('lookup','reverse','mapping','chain')


def sample(rng,task=None,ood=False,paraphrase=False):
    task = task or rng.choice(TASKS)
    n = rng.randint(7,9) if ood else rng.randint(3,5)
    lang = rng.choice(('ko','en'))
    if task == 'lookup':
        names = rng.sample(list('ABCDEFGHIJKL'),n)
        values = rng.sample(list('0123456789'),n)
        query = rng.choice(names)
        pairs = '; '.join(f'{k}={v}' for k,v in zip(names,values))
        text = f'기억: {pairs}. 질문: {query}의 값?' if lang=='ko' else f'Memory: {pairs}. Value of {query}?'
        if paraphrase:
            text = f'표 {pairs}. {query}에 해당하는 값을 알려줘.' if lang=='ko' else f'Table {pairs}. Retrieve {query}.'
        target = values[names.index(query)]
    elif task == 'reverse':
        values = [rng.choice('0123456789') for _ in range(n)]
        sequence = ' '.join(values)
        text = f'순서를 뒤집어: {sequence}' if lang=='ko' else f'Reverse: {sequence}'
        if paraphrase:
            text = f'{sequence}를 끝에서 처음 순서로 써.' if lang=='ko' else f'Write {sequence} backwards.'
        target = ' '.join(reversed(values))
    elif task == 'mapping':
        names = rng.sample(list('ABCDEF'),4)
        values = rng.sample(list('0123456789'),4)
        table = dict(zip(names,values))
        sequence = [rng.choice(names) for _ in range(n)]
        examples = '; '.join(f'{k}->{v}' for k,v in table.items())
        text = f'예시: {examples}. 적용: {" ".join(sequence)}' if lang=='ko' else f'Examples: {examples}. Apply: {" ".join(sequence)}'
        if paraphrase:
            text = f'규칙 {examples}. 같은 규칙으로 {" ".join(sequence)}를 바꿔.' if lang=='ko' else f'Rules {examples}. Convert {" ".join(sequence)}.'
        target = ' '.join(table[k] for k in sequence)
    else:
        names = rng.sample(list('ABCDEFGHIJKL'),n+1)
        links = list(zip(names[:-1],names[1:]))
        rng.shuffle(links)
        hops = rng.randint(4,min(6,n)) if ood else rng.randint(1,min(3,n))
        relations = '; '.join(f'{a}>{b}' for a,b in links)
        text = f'관계: {relations}. 시작: {names[0]}. {hops}번 이동하면?' if lang=='ko' else f'Links: {relations}. Start: {names[0]}. Move {hops} times.'
        if paraphrase:
            text = f'{relations}. {names[0]}에서 화살표를 {hops}번 따라가.' if lang=='ko' else f'{relations}. Follow {hops} arrows from {names[0]}.'
        target = names[hops]
    return {'input':text,'target':target,'task':task,'language':lang}


def read_jsonl(path):
    rows = []
    with Path(path).open(encoding='utf-8') as file:
        for line_number,line in enumerate(file,1):
            if not line.strip():
                continue
            row = json.loads(line)
            if not isinstance(row.get('input'),str) or not isinstance(row.get('target'),str):
                raise ValueError(f'{path}:{line_number}: input/target 문자열이 필요합니다.')
            rows.append(row)
    if not rows:
        raise ValueError('데이터가 비어 있습니다.')
    return rows


def write_jsonl(path,rows):
    Path(path).parent.mkdir(parents=True,exist_ok=True)
    Path(path).write_text(''.join(json.dumps(r,ensure_ascii=False)+'\n' for r in rows),encoding='utf-8')


def build(directory,train_size=12000,eval_size=256,seed=41):
    directory = Path(directory)
    directory.mkdir(parents=True,exist_ok=True)
    rng, seen = random.Random(seed),set()
    spec = [('train',train_size,False,False),('validation',eval_size,False,False),
            ('test',eval_size,False,False),('long',eval_size,True,False),
            ('paraphrase',eval_size,False,True)]
    manifest = {'seed':seed,'splits':{},'deduplication':'Exact prompt disjoint across ALL splits; templates shared except paraphrase.'}
    for name,size,ood,para in spec:
        rows = []
        while len(rows)<size:
            row = sample(rng,TASKS[len(rows)%len(TASKS)],ood,para)
            if row['input'] in seen:
                continue
            seen.add(row['input']); rows.append(row)
        path = directory/(name+'.jsonl')
        write_jsonl(path,rows)
        manifest['splits'][name] = {'examples':size,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
    (directory/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
    return manifest


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--directory',default=str(ROOT/'data'))
    parser.add_argument('--train-size',type=int,default=12000)
    parser.add_argument('--eval-size',type=int,default=256)
    args = parser.parse_args()
    print(json.dumps(build(args.directory,args.train_size,args.eval_size),indent=2))

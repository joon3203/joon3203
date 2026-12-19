"""Generate a fresh disjoint final evaluation after pilot-driven design changes.

Never called by train.py. Refuses to overwrite an existing locked split.
"""
import hashlib
import json
from pathlib import Path
import random
from data import read_jsonl,write_jsonl,sample,TASKS


def main():
    root=Path(__file__).parent/'data'
    final=root/'final'
    if final.exists():
        raise SystemExit('Final evaluation already exists; leaving it unchanged.')
    seen={row['input'] for file in root.glob('*.jsonl') for row in read_jsonl(file)}
    rng=random.Random(281024)
    manifest={'seed':281024,'excluded_existing_prompts':len(seen),'splits':{},
              'policy':'Generated once after pilot design change. Not used for model selection or training.'}
    for name,ood,para in [('test',False,False),('long',True,False),('paraphrase',False,True)]:
        rows=[]
        while len(rows)<512:
            row=sample(rng,TASKS[len(rows)%4],ood,para)
            if row['input'] in seen:
                continue
            seen.add(row['input']); rows.append(row)
        path=final/f'{name}.jsonl'
        write_jsonl(path,rows)
        manifest['splits'][name]={'examples':len(rows),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
    (final/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
    print(json.dumps(manifest,indent=2))


if __name__=='__main__':
    main()

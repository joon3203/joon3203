"""Isolated correction experiment; does not modify the default/user checkpoint."""
import json
from pathlib import Path
import random
import torch
from model import load_checkpoint
from data import sample,read_jsonl,write_jsonl
from chat import predict
from adapt import adapt


def main():
    torch.set_num_threads(2)
    root=Path(__file__).parent
    model,_=load_checkpoint(root/'checkpoints/loop.pt')
    device=torch.device('cpu')
    seen={row['input'] for file in (root/'data').rglob('*.jsonl') for row in read_jsonl(file)}
    rng=random.Random(30019)
    selected=None
    for attempt in range(64):
        row=sample(rng,task='chain')
        if row['input'] in seen:
            continue
        before=predict(model,row['input'],device)
        if before['answer']!=row['target']:
            selected=row; break
    if selected is None:
        raise RuntimeError('오답 예시를 찾지 못했습니다. 실험을 변경하지 않고 중단합니다.')
    folder=root/'experiments'
    folder.mkdir(exist_ok=True)
    feedback=folder/'feedback_example.jsonl'
    output=folder/'feedback_demo.pt'
    write_jsonl(feedback,[selected])
    report=adapt(model,feedback,root/'data/train.jsonl',root/'data/validation.jsonl',output,device,steps=120)
    after=predict(model,selected['input'],device)
    result={'example':selected,'before':before,'after':after,'adaptation':report,
            'selection':'First incorrect generated chain example from seed 30019, excluding all dataset prompts',
            'warning':'Fit to one correction is NOT generalization. This candidate is isolated from the evaluated base model.'}
    if report['promoted']:
        restored,_=load_checkpoint(output)
        result['after_restart']=predict(restored,selected['input'],device)
    (folder/'feedback_demo.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps(result,ensure_ascii=False,indent=2))


if __name__=='__main__':
    main()

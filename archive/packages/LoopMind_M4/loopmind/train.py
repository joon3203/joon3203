import argparse
from dataclasses import asdict
import json
from pathlib import Path
import random
import time
import torch
from torch.nn import functional as F
from data import read_jsonl
from model import Config,Reasoner,choose_device,count_parameters,save_checkpoint,synchronize,load_checkpoint
from tokenizer import batch,decode,PAD


@torch.no_grad()
def evaluate(model,rows,device,batch_size=32,steps=None):
    model.eval()
    counters, examples = {},[]
    total_loss,total_tokens = 0.,0
    start = time.perf_counter()
    for offset in range(0,len(rows),batch_size):
        part = rows[offset:offset+batch_size]
        x,y = batch(part,device,model.config.max_input,model.config.max_output)
        logits = model(x,steps=steps)
        total_loss += float(F.cross_entropy(logits.flatten(0,1),y.flatten(),ignore_index=PAD,reduction='sum'))
        total_tokens += int(y.ne(PAD).sum())
        predicted = logits.argmax(-1).cpu().tolist()
        for row,ids in zip(part,predicted):
            answer = decode(ids)
            correct = answer == row['target']
            for key in ('all',row.get('task','custom'),'language:'+row.get('language','custom')):
                n,k = counters.get(key,(0,0))
                counters[key] = (n+1,k+correct)
            if len(examples)<12:
                examples.append({'input':row['input'],'target':row['target'],'predicted':answer,'correct':correct})
    synchronize(device)
    return {'exact_match':{k:{'n':n,'correct':v,'accuracy':v/n} for k,(n,v) in counters.items()},
            'loss_per_target_token':total_loss/total_tokens,'seconds':time.perf_counter()-start,'examples':examples}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--kind',choices=['loop','transformer'],default='loop')
    parser.add_argument('--width',type=int,default=64)
    parser.add_argument('--layers',type=int,default=3)
    parser.add_argument('--iterations',type=int,default=3)
    parser.add_argument('--steps',type=int,default=2000)
    parser.add_argument('--batch-size',type=int,default=32)
    parser.add_argument('--seed',type=int,default=17)
    parser.add_argument('--device',default='auto',choices=['auto','cpu','mps','cuda'])
    parser.add_argument('--data',default=str(Path(__file__).parent/'data'))
    parser.add_argument('--output')
    parser.add_argument('--init',help='기존 가중치에서 시작; optimizer 상태는 새로 생성')
    parser.add_argument('--threads',type=int,default=2)
    parser.add_argument('--no-local-encoder',action='store_true',help='초기 pilot 구조 재현용')
    args = parser.parse_args()
    if args.steps<1 or args.batch_size<1:
        raise ValueError('steps와 batch-size는 양수여야 합니다.')
    torch.set_num_threads(args.threads)
    torch.manual_seed(args.seed)
    rng = random.Random(args.seed)
    device = choose_device(args.device)
    model = Reasoner(Config(kind=args.kind,width=args.width,layers=args.layers,steps=args.iterations,local_encoder=not args.no_local_encoder)).to(device)
    if args.init:
        model,_ = load_checkpoint(args.init,device)
    root = Path(args.data)
    training,validation = read_jsonl(root/'train.jsonl'),read_jsonl(root/'validation.jsonl')
    # Preflight prevents a corrupt/oversized dataset from failing mid-training.
    for row in training+validation:
        batch([row],max_input=model.config.max_input,max_output=model.config.max_output)
    output = Path(args.output or Path(__file__).parent/'checkpoints'/f'{args.kind}.pt')
    optimizer = torch.optim.AdamW(model.parameters(),lr=.002,weight_decay=.01)
    history = []
    initial = evaluate(model,validation,device,args.batch_size)
    best = -1.
    start = time.perf_counter()
    for step in range(1,args.steps+1):
        model.train()
        rows = rng.choices(training,k=args.batch_size)
        x,y = batch(rows,device,model.config.max_input,model.config.max_output)
        fraction = step/args.steps
        lr = .002*min(1.,step/50)*max(.15,1.-fraction)
        for group in optimizer.param_groups:
            group['lr'] = lr
        optimizer.zero_grad(set_to_none=True)
        logits = model(x)
        loss = F.cross_entropy(logits.flatten(0,1),y.flatten(),ignore_index=PAD)
        if not torch.isfinite(loss):
            raise RuntimeError('학습 손실이 유한하지 않습니다. 체크포인트를 덮어쓰지 않습니다.')
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(),1.)
        optimizer.step()
        if step%200 == 0 or step==args.steps:
            score = evaluate(model,validation,device,args.batch_size)
            record = {'step':step,'training_loss':float(loss.detach()),
                      'validation_accuracy':score['exact_match']['all']['accuracy'],
                      'validation_loss':score['loss_per_target_token'],'elapsed_seconds':time.perf_counter()-start}
            history.append(record)
            print(json.dumps(record),flush=True)
            if record['validation_accuracy'] > best:
                best = record['validation_accuracy']
                save_checkpoint(output,model,{'training_seed':args.seed,'best_step':step,'validation_accuracy':best,
                                              'torch':str(torch.__version__),'training_examples':len(training)})
    synchronize(device)
    metadata = {'config':asdict(model.config),'parameters':count_parameters(model),'device':str(device),
                'steps':args.steps,'batch_size':args.batch_size,'seed':args.seed,
                'examples_presented':args.steps*args.batch_size,'unique_training_rows':len(training),
                'seconds':time.perf_counter()-start,'initial_validation':initial,'history':history,
                'checkpoint_selection':'highest validation exact match; test is not used'}
    output.with_suffix('.training.json').write_text(json.dumps(metadata,ensure_ascii=False,indent=2),encoding='utf-8')
    print(f'Saved {output}; parameters={count_parameters(model)}; best validation={best:.3f}',flush=True)


if __name__ == '__main__':
    main()

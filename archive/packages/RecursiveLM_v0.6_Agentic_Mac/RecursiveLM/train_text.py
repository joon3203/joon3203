"""Optional byte-level pretraining for the from-scratch GPT on user-owned text.

Usage: python train_text.py --input data/my_corpus.txt --model checkpoints/text_gpt.pt
Requires enough text for meaningful modeling; this is NOT a foundation-model trainer.
"""
import argparse
import json
from pathlib import Path
import torch
from rsi_lm import Config, GPT, choose_device, load, save


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--input', required=True, help='UTF-8 text corpus; use only content you have rights to train on')
    p.add_argument('--model', default='checkpoints/text_gpt.pt')
    p.add_argument('--steps', type=int, default=500)
    p.add_argument('--batch-size', type=int, default=16)
    p.add_argument('--lr', type=float, default=0.0005)
    p.add_argument('--context', type=int, default=128)
    p.add_argument('--width', type=int, default=128)
    p.add_argument('--layers', type=int, default=3)
    p.add_argument('--heads', type=int, default=4)
    p.add_argument('--device', default='auto')
    p.add_argument('--seed', type=int, default=42)
    args = p.parse_args()
    if args.context < 8:
        p.error('--context must be >=8')
    torch.manual_seed(args.seed)
    data = Path(args.input).read_bytes()
    if len(data) < args.context * 3:
        p.error('Corpus is too small (need at least 3x context length)')
    device = choose_device(args.device)
    if Path(args.model).exists():
        model, meta = load(args.model, device)
        if model.cfg.context != args.context:
            p.error(f'Existing checkpoint has context={model.cfg.context}')
    else:
        model = GPT(Config(context=args.context, d_model=args.width,
                           heads=args.heads,layers=args.layers)).to(device)
        meta = {'source':str(args.input), 'steps':0}
    # Held-out contiguous tail, no overlap with training windows.
    cut = max(args.context + 2, int(len(data)*0.90))
    if len(data)-cut <= args.context:
        cut = len(data)-args.context-2
    train_data = torch.tensor(list(data[:cut]), dtype=torch.long)
    val_data = torch.tensor(list(data[cut:]), dtype=torch.long)
    if len(train_data) <= args.context or len(val_data) <= args.context:
        p.error('Corpus too small for disjoint train/val windows')
    opt = torch.optim.AdamW(model.parameters(), lr=args.lr)
    g = torch.Generator(device='cpu').manual_seed(args.seed)
    def batch(stream, batch_size):
        starts = torch.randint(0,len(stream)-args.context,(batch_size,),generator=g)
        x = torch.stack([stream[i:i+args.context] for i in starts]).to(device)
        y = torch.stack([stream[i+1:i+args.context+1] for i in starts]).to(device)
        return x, y
    for i in range(args.steps):
        model.train()
        x,y = batch(train_data,args.batch_size)
        _,loss = model(x,y)
        opt.zero_grad(set_to_none=True)
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(),1.)
        opt.step()
    model.eval()
    with torch.inference_mode():
        x,y=batch(val_data,min(args.batch_size,8))
        _,vloss=model(x,y)
    meta['steps']=meta.get('steps',0)+args.steps
    meta['text_validation_nll']=float(vloss)
    save(args.model,model,meta)
    print(json.dumps({'model':args.model,'device':str(device),'steps':meta['steps'],
                      'validation_nll':float(vloss)},indent=2))

if __name__ == '__main__':
    main()

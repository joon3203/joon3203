import argparse
import json
from pathlib import Path
import torch
from data import read_jsonl
from model import choose_device,load_checkpoint,count_parameters
from train import evaluate


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--device',default='auto')
    parser.add_argument('--checkpoints',nargs='+',default=['checkpoints/loop.pt','checkpoints/transformer.pt'])
    parser.add_argument('--split-dir',default='data/final')
    args = parser.parse_args()
    torch.set_num_threads(2)
    device = choose_device(args.device)
    root = Path(__file__).parent
    split_dir=Path(args.split_dir)
    if not split_dir.is_absolute():
        split_dir=root/split_dir
    results = {'device':str(device),'torch':str(torch.__version__),'models':{},
               'evaluation_directory':str(split_dir.relative_to(root)) if split_dir.is_relative_to(root) else str(split_dir),
               'limitations':['One training seed','Synthetic tasks, not general language','Not FLOP-matched','M4 hardware not tested here']}
    for path in args.checkpoints:
        path = Path(path)
        if not path.is_absolute():
            path = root/path
        model,saved = load_checkpoint(path,device)
        entry = {'parameters':count_parameters(model),'metadata':saved['metadata'],'splits':{}}
        for split in ('test','long','paraphrase'):
            entry['splits'][split] = evaluate(model,read_jsonl(split_dir/f'{split}.jsonl'),device)
        if model.config.kind=='loop':
            entry['iteration_ablation'] = {str(n):evaluate(model,read_jsonl(split_dir/'test.jsonl'),device,steps=n)['exact_match']['all'] for n in (1,2,3,6)}
        results['models'][path.stem] = entry
    (root/'results.json').write_text(json.dumps(results,ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps(results,ensure_ascii=False,indent=2))


if __name__ == '__main__':
    main()

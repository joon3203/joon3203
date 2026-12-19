"""Online synthetic supervision; no corpus, tokenizer, or next-token loss."""
import argparse
import json
from pathlib import Path
import time
import torch
from core import GeometricProposal, normalize, synthetic


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--steps', type=int, default=1200)
    parser.add_argument('--seed', type=int, default=17)
    parser.add_argument('--output', default=str(Path(__file__).with_name('checkpoint.pt')))
    args = parser.parse_args()
    torch.set_num_threads(1)
    torch.manual_seed(args.seed)
    gen = torch.Generator().manual_seed(args.seed)
    model = GeometricProposal()
    optimizer = torch.optim.Adam(model.parameters(), lr=2e-3)
    start = time.perf_counter()
    for step in range(args.steps):
        x, y, angle, reflection = synthetic(128, 5, gen)
        x[reflection, :, 0] *= -1
        xn, _, _ = normalize(x)
        yn, _, _ = normalize(y)
        predicted = model(xn, yn)
        target = torch.stack((angle.cos(), angle.sin()), -1)
        loss = (predicted-target).square().sum(-1).mean()
        optimizer.zero_grad()
        loss.backward()
        optimizer.step()
        if (step+1) % 300 == 0:
            print(f'step={step+1} loss={loss.item():.6f}', flush=True)
    metadata = {'seed':args.seed, 'steps':args.steps, 'training_examples':args.steps*128,
                'parameters':sum(p.numel() for p in model.parameters()),
                'seconds':time.perf_counter()-start, 'torch':str(torch.__version__),
                'scope':'ordered 2D similarity transforms; rotation proposer only'}
    torch.save({'state_dict':model.state_dict(), 'metadata':metadata}, args.output)
    Path(args.output).with_suffix('.json').write_text(json.dumps(metadata, indent=2), encoding='utf-8')
    print(json.dumps(metadata, indent=2))


if __name__ == '__main__':
    main()

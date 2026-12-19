"""Preflight includes a real optimizer step and checkpoint inference on device."""
import json
from pathlib import Path
import platform
import sys
import torch
from model import Config,Reasoner,choose_device,load_checkpoint
from tokenizer import batch


def main():
    device=choose_device()
    result={'python':sys.version,'architecture':platform.machine(),'torch':str(torch.__version__),
            'device':str(device),'mps_available':torch.backends.mps.is_available()}
    x,y=batch([{'input':'순서를 뒤집어: 1 2 3','target':'3 2 1'}],device)
    model=Reasoner(Config()).to(device)
    optimizer=torch.optim.AdamW(model.parameters(),lr=.001)
    optimizer.zero_grad()
    loss=torch.nn.functional.cross_entropy(model(x).flatten(0,1),y.flatten(),ignore_index=0)
    loss.backward(); optimizer.step()
    assert torch.isfinite(loss)
    result['optimizer_step']='passed'
    root=Path(__file__).parent
    for name in ('loop','transformer'):
        path=root/'checkpoints'/f'{name}.pt'
        if path.is_file():
            trained,_=load_checkpoint(path,device)
            with torch.no_grad():
                assert torch.isfinite(trained(x)).all()
            result[name+'_checkpoint']='passed'
    print(json.dumps(result,ensure_ascii=False,indent=2))


if __name__=='__main__':
    main()

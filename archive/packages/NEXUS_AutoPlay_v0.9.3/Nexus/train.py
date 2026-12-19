"""Distill synthetic tactical rules into a portable float32 policy."""
import torch
import numpy as np
from policy import teacher,WEIGHTS

def train():
    torch.manual_seed(77)
    torch.set_num_threads(2)
    rng=np.random.default_rng(77)
    x=rng.random((66000,10),dtype=np.float32)
    for j,p in [(3,.1),(4,.5),(7,.5),(9,.5)]:
        x[:,j]=x[:,j]<p
    x[:,2]*=.55
    x[:,5]=np.where(x[:,9],x[:,5]*.64,1.)
    y=torch.tensor([teacher(f) for f in x.tolist()])
    x=torch.from_numpy(x)
    model=torch.nn.Sequential(torch.nn.Linear(10,48),torch.nn.ReLU(),torch.nn.Linear(48,7))
    opt=torch.optim.Adam(model.parameters(),lr=.008)
    for epoch in range(42):
        for idx in torch.randperm(60000).split(512):
            loss=torch.nn.functional.cross_entropy(model(x[idx]),y[idx])
            opt.zero_grad()
            loss.backward()
            opt.step()
    print('held-out teacher agreement',float((model(x[60000:]).argmax(1)==y[60000:]).float().mean()))
    a,b,c,d=[p.detach().numpy() for p in model.parameters()]
    np.savez(WEIGHTS,a=a.T.copy(),b=b,c=c.T.copy(),d=d)
if __name__=='__main__': train()

"""Recurrent latent workspace vs untied token Transformer.

Both predict all answer positions in parallel. No task-specific solver is used.
Inspired by Perceiver / Universal Transformer; novelty is NOT claimed.
"""
from dataclasses import dataclass, asdict
import math
import torch
from torch import nn
from tokenizer import VOCAB_SIZE, PAD


@dataclass
class Config:
    kind: str = 'loop'
    width: int = 64
    heads: int = 4
    slots: int = 16
    steps: int = 3
    layers: int = 3
    max_input: int = 384
    max_output: int = 24
    local_encoder: bool = True


def positions(length, width, device):
    pos = torch.arange(length, device=device, dtype=torch.float32)[:,None]
    frequency = torch.exp(torch.arange(0,width,2,device=device,dtype=torch.float32)*(-math.log(10000.)/width))
    signal = torch.zeros(length,width,device=device)
    signal[:,0::2] = (pos*frequency).sin()
    signal[:,1::2] = (pos*frequency).cos()
    return signal


class Attention(nn.Module):
    def __init__(self,width,heads):
        super().__init__()
        self.heads, self.head_dim = heads, width//heads
        self.q = nn.Linear(width,width)
        self.k = nn.Linear(width,width)
        self.v = nn.Linear(width,width)
        self.out = nn.Linear(width,width)

    def forward(self,query,memory,mask=None):
        b,n,d = query.shape
        def split(x):
            return x.view(b,-1,self.heads,self.head_dim).transpose(1,2)
        q,k,v = split(self.q(query)),split(self.k(memory)),split(self.v(memory))
        score = q @ k.transpose(-1,-2) / math.sqrt(self.head_dim)
        if mask is not None:
            score = score.masked_fill(mask[:,None,None,:],-1e4)
        weights = score.softmax(-1)
        return self.out((weights @ v).transpose(1,2).reshape(b,n,d))


class Block(nn.Module):
    def __init__(self,width,heads,cross=False):
        super().__init__()
        self.norm1 = nn.LayerNorm(width)
        self.norm2 = nn.LayerNorm(width)
        self.attn = Attention(width,heads)
        self.ff = nn.Sequential(nn.Linear(width,width*2),nn.GELU(),nn.Linear(width*2,width))
        self.cross = cross

    def forward(self,x,memory=None,mask=None):
        q = self.norm1(x)
        x = x + self.attn(q, memory if self.cross else q, mask)
        return x + self.ff(self.norm2(x))


class Reasoner(nn.Module):
    def __init__(self,config):
        super().__init__()
        self.config = config
        d,h = config.width,config.heads
        self.embedding = nn.Embedding(VOCAB_SIZE,d,padding_idx=PAD)
        self.input_norm = nn.LayerNorm(d)
        # Shared in BOTH compared models. Learns local byte grouping, not rules.
        if config.local_encoder:
            self.local = nn.Sequential(nn.Conv1d(d,d,5,padding=2),nn.GELU(),
                                       nn.Conv1d(d,d,5,padding=2))
        if config.kind == 'loop':
            self.slots = nn.Parameter(torch.randn(config.slots,d)*.02)
            self.read = Block(d,h,cross=True)
            self.think = Block(d,h)
            self.step_scale = nn.Parameter(torch.tensor(.5))
        elif config.kind == 'transformer':
            self.layers = nn.ModuleList(Block(d,h) for _ in range(config.layers))
        else:
            raise ValueError('unknown architecture')
        self.answers = nn.Parameter(torch.randn(config.max_output,d)*.02)
        self.decode = Block(d,h,cross=True)
        self.output = nn.Sequential(nn.LayerNorm(d),nn.Linear(d,VOCAB_SIZE))

    def forward(self,x,steps=None,return_trace=False):
        if x.shape[1] > self.config.max_input:
            raise ValueError('context limit exceeded')
        padding = x.eq(PAD)
        embedded = self.embedding(x)
        if self.config.local_encoder:
            # Mask between convolutions to prevent padding length leakage.
            z = self.local[0](embedded.transpose(1,2))
            z = self.local[1](z).masked_fill(padding[:,None,:],0.)
            z = self.local[2](z).transpose(1,2).masked_fill(padding[:,:,None],0.)
            embedded = embedded+z
        memory = self.input_norm(embedded+positions(x.shape[1],self.config.width,x.device))
        trace = []
        if self.config.kind == 'loop':
            count = self.config.steps if steps is None else steps
            if not 1 <= count <= 16:
                raise ValueError('반복 횟수는 1~16입니다.')
            state = self.slots[None].expand(x.shape[0],-1,-1)
            for index in range(count):
                old = state
                candidate = self.think(self.read(state,memory,padding))
                state = old + self.step_scale.sigmoid()*(candidate-old)
                if return_trace:
                    trace.append(float((state-old).detach().square().mean().sqrt()))
            mask = None
        else:
            state = memory
            for layer in self.layers:
                state = layer(state,mask=padding)
            mask = padding
        query = self.answers[None].expand(x.shape[0],-1,-1)+positions(self.config.max_output,self.config.width,x.device)
        logits = self.output(self.decode(query,state,mask))
        return (logits,trace) if return_trace else logits


def count_parameters(model):
    return sum(p.numel() for p in model.parameters())


def choose_device(request='auto'):
    if request != 'auto':
        if request == 'mps' and not torch.backends.mps.is_available():
            raise RuntimeError('MPS 사용 불가. --device cpu로 실행하세요.')
        return torch.device(request)
    if torch.backends.mps.is_available():
        return torch.device('mps')
    if torch.cuda.is_available():
        return torch.device('cuda')
    return torch.device('cpu')


def synchronize(device):
    if device.type == 'mps':
        torch.mps.synchronize()
    elif device.type == 'cuda':
        torch.cuda.synchronize()


def load_checkpoint(path,device='cpu'):
    saved = torch.load(path,map_location='cpu',weights_only=True)
    if saved.get('format_version') != 1:
        raise ValueError('지원하지 않는 체크포인트입니다.')
    model = Reasoner(Config(**saved['config']))
    model.load_state_dict(saved['state_dict'])
    return model.to(device), saved


def save_checkpoint(path,model,metadata=None):
    from pathlib import Path
    path = Path(path)
    path.parent.mkdir(parents=True,exist_ok=True)
    temp = path.with_suffix('.tmp')
    payload = {'format_version':1,'config':asdict(model.config),
               'state_dict':{k:v.detach().cpu() for k,v in model.state_dict().items()},
               'metadata':metadata or {}}
    torch.save(payload,temp)
    temp.replace(path)

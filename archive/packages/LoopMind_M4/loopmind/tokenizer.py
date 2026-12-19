"""Lossless UTF-8 bytes: no command parser and no pretrained tokenizer."""
import torch

PAD, EOS, BOS = 0, 1, 2
VOCAB_SIZE = 259


def encode(text, limit):
    if not isinstance(text, str) or not text.strip():
        raise ValueError('빈 문자열은 사용할 수 없습니다.')
    ids = [BOS] + [b+3 for b in text.encode('utf-8')] + [EOS]
    if len(ids) > limit:
        raise ValueError(f'입력이 너무 깁니다: {len(ids)} > {limit} UTF-8 토큰. 자동으로 자르지 않습니다.')
    return ids


def decode(ids):
    values = []
    for token in ids:
        token = int(token)
        if token == EOS:
            break
        if token >= 3:
            values.append(token-3)
    return bytes(values).decode('utf-8', errors='replace')


def batch(rows, device='cpu', max_input=384, max_output=24):
    inputs = [encode(row['input'], max_input) for row in rows]
    targets = [encode(row['target'], max_output+1)[1:] for row in rows]
    x = torch.full((len(rows), max(map(len,inputs))), PAD, dtype=torch.long)
    y = torch.full((len(rows), max_output), PAD, dtype=torch.long)
    for i,(source,target) in enumerate(zip(inputs,targets)):
        x[i,:len(source)] = torch.tensor(source)
        y[i,:len(target)] = torch.tensor(target)
    return x.to(device), y.to(device)


def input_tensor(text, limit=384, device='cpu'):
    return torch.tensor([encode(text,limit)],dtype=torch.long,device=device)

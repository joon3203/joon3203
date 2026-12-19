"""Practical RSI experiment using an actual pretrained conversational LLM + LoRA.

The base is a real public LLM. Only its LoRA adapter changes. The model proposes
addition problems, attempts to solve them, and its verified successes become new
fine-tuning examples. An immutable validation split gates updates. This is bounded
self-training, NOT an autonomous general recursive self-improvement system.

Install: pip install -r requirements-pretrained.txt
"""
from __future__ import annotations
import argparse
import hashlib
import json
import random
import re
from pathlib import Path

import torch
from rsi_lm import choose_device

BASE = 'Qwen/Qwen2.5-0.5B-Instruct'
SYSTEM = 'You solve arithmetic problems. Return only the numerical answer; no explanation.'


def group(a, b):
    h = hashlib.sha256(f'llm-v1:{a},{b}'.encode()).digest()[0] % 10
    return 'train' if h < 8 else ('val' if h == 8 else 'test')


def selected_pairs(which, count, seed=92):
    pairs = [(a,b) for a in range(10,100) for b in range(10,100) if group(a,b) == which]
    rng = random.Random(seed)
    return rng.sample(pairs, min(count,len(pairs)))


def get_components(base_id, adapter, device):
    from transformers import AutoTokenizer, AutoModelForCausalLM
    from peft import LoraConfig, get_peft_model, PeftModel
    tok = AutoTokenizer.from_pretrained(base_id)
    if tok.pad_token is None:
        tok.pad_token = tok.eos_token
    # fp32 for portable MPS training. FP16 can be less reliable depending on setup.
    base = AutoModelForCausalLM.from_pretrained(base_id, dtype=torch.float32)
    base.config.use_cache = False
    base.to(device)
    if (Path(adapter) / 'adapter_config.json').exists():
        model = PeftModel.from_pretrained(base, adapter, is_trainable=True)
    else:
        config = LoraConfig(r=8, lora_alpha=16, lora_dropout=0.0,
                            target_modules=['q_proj', 'v_proj'], bias='none',
                            task_type='CAUSAL_LM')
        model = get_peft_model(base, config)
        Path(adapter).mkdir(parents=True, exist_ok=True)
        model.save_pretrained(adapter)
    return tok, model


# Separate chat inference from the LoRA arithmetic research model.
CHAT_MODELS = {
    '0.5b': 'Qwen/Qwen2.5-0.5B-Instruct',
    '1.5b': 'Qwen/Qwen2.5-1.5B-Instruct',
    '3b': 'Qwen/Qwen2.5-3B-Instruct',
    'coder7b': 'Qwen/Qwen2.5-Coder-7B-Instruct',
}
CHAT_SYSTEM = (
    '너는 RecursiveLM 프로젝트의 로컬 대화 모델이다. ' 
    '사용자가 한국어로 말하면 한국어로 자연스럽고 구체적으로 답한다. ' 
    '실제로 제공되지 않은 인터넷 검색, 코드 실행, 파일 변경, 모델 학습 등을 했다고 주장하지 않는다. ' 
    '현재 이 채팅에는 검색 도구나 실행 도구가 연결되어 있지 않다. ' 
    '별도 RSI 연구실은 두 자리 수 덧셈 문제를 대상으로 하는 제한적 LoRA 학습 실험이며, ' 
    '이 채팅 모델이 자기 지능을 지속적으로 개선했다는 의미는 아니다. ' 
    '사용자 질문에 직접 답하고, 모르는 것은 모른다고 설명한다.'
)

def get_chat_components(base_id, device):
    """Read-only, unmodified pretrained LLM for chat; no randomly initialized adapter."""
    from transformers import AutoTokenizer, AutoModelForCausalLM
    if base_id not in CHAT_MODELS.values():
        raise ValueError('지원되지 않는 채팅 모델입니다.')
    tokenizer = AutoTokenizer.from_pretrained(base_id)
    if tokenizer.pad_token is None:
        tokenizer.pad_token = tokenizer.eos_token
    # On Apple Silicon MPS, half precision permits 3B models on ordinary Macs.
    dtype = torch.float16 if str(device) in ('mps', 'cuda') else torch.float32
    model = AutoModelForCausalLM.from_pretrained(base_id, dtype=dtype)
    model.to(device)
    model.eval()
    return tokenizer, model

def chat_messages(history):
    """Ground the assistant; do not leak the arithmetic-only training prompt into chat."""
    if not history or history[-1].get('role') != 'user':
        raise ValueError('마지막 메시지는 사용자 메시지여야 합니다.')
    return [{'role': 'system', 'content': CHAT_SYSTEM}, *history[-15:]]


def prompt_msgs(a, b):
    return [{'role': 'system', 'content': SYSTEM},
            {'role': 'user', 'content': f'Calculate {a}+{b}.'}]


def chat_input_ids(tok, messages):
    """Tokenize a chat across Transformers 4.x and 5.x.

    Transformers 5 changed apply_chat_template(tokenize=True) to return a
    BatchEncoding. Building explicit input_ids/attention_mask avoids handing
    the container to generate(), which raises AttributeError: shape.
    """
    text = tok.apply_chat_template(messages, tokenize=False,
                                   add_generation_prompt=True)
    return tok(text, return_tensors='pt', add_special_tokens=False)


@torch.inference_mode()
def respond(tok, model, messages, max_new_tokens=12, temperature=0.0):
    model.eval()
    batch = chat_input_ids(tok, messages)
    device = next(model.parameters()).device
    input_ids = batch['input_ids'].to(device)
    attention_mask = batch['attention_mask'].to(device)
    params = {'max_new_tokens': max_new_tokens,
              'pad_token_id': tok.pad_token_id,
              'do_sample': temperature > 0}
    if temperature > 0:
        params['temperature'] = temperature
    output = model.generate(input_ids=input_ids, attention_mask=attention_mask,
                            **params)
    return tok.decode(output[0, input_ids.shape[-1]:],
                      skip_special_tokens=True).strip()


def answer(tok, model, a, b):
    text = respond(tok, model, prompt_msgs(a,b), max_new_tokens=8)
    match = re.fullmatch(r'\s*(\d{1,3})\s*', text)
    return int(match.group(1)) if match else None


def propose(tok, model, temp):
    msgs = [{'role':'system','content':'You generate arithmetic practice questions.'},
            {'role':'user','content': 'Give one random two-digit addition exercise. '
             'Exactly the format 23+46. No words, spaces or answer.'}]
    result = respond(tok, model, msgs, max_new_tokens=14, temperature=temp)
    match = re.fullmatch(r'\s*(\d{2})\+(\d{2})\s*', result)
    if match is None:
        return None
    return int(match.group(1)), int(match.group(2))


def evaluate(tok, model, which, n):
    pairs = selected_pairs(which, n)
    hits = sum(answer(tok, model, a, b) == a + b for a,b in pairs)
    return {'split':which, 'correct':hits, 'total':len(pairs),
            'accuracy':hits/len(pairs) if pairs else 0}


def batch_for(tok, examples, device):
    items = []
    for a,b in examples:
        prefix = tok.encode(tok.apply_chat_template(prompt_msgs(a,b), tokenize=False,
                                                       add_generation_prompt=True),
                            add_special_tokens=False)
        ending = tok.encode(str(a+b), add_special_tokens=False) + [tok.eos_token_id]
        ids = prefix + ending
        labels = [-100]*len(prefix) + ending
        items.append((ids, labels))
    n = max(len(ids) for ids,_ in items)
    pad = tok.pad_token_id
    input_ids = torch.full((len(items),n),pad,dtype=torch.long)
    attention_mask = torch.zeros((len(items),n),dtype=torch.long)
    target = torch.full((len(items),n),-100,dtype=torch.long)
    for i,(ids, labels) in enumerate(items):
        input_ids[i,:len(ids)] = torch.tensor(ids)
        target[i,:len(labels)] = torch.tensor(labels)
        attention_mask[i,:len(ids)] = 1
    return {'input_ids':input_ids.to(device),
            'attention_mask':attention_mask.to(device),'labels':target.to(device)}


def finetune(tok, model, examples, steps, lr, batch_size, seed):
    if not examples or steps <= 0:
        raise ValueError('Need positive steps and nonempty examples')
    optimizer = torch.optim.AdamW([p for p in model.parameters() if p.requires_grad],lr=lr)
    rng = random.Random(seed)
    device = next(model.parameters()).device
    losses = []
    model.train()
    for i in range(steps):
        sub = rng.choices(examples,k=batch_size)
        batch = batch_for(tok,sub,device)
        loss = model(**batch).loss
        if not torch.isfinite(loss):
            raise RuntimeError('Invalid training loss; reject update')
        optimizer.zero_grad(set_to_none=True)
        loss.backward()
        torch.nn.utils.clip_grad_norm_([p for p in model.parameters() if p.requires_grad],1.)
        optimizer.step()
        losses.append(float(loss.detach().cpu()))
    model.eval()
    return sum(losses)/len(losses)


def run(args, components=None, on_event=None, should_stop=None):
    device = choose_device(args.device)
    if components is None:
        print('Loading',args.base,'on',device,flush=True)
        tok, model = get_components(args.base, args.adapter, device)
    else:
        tok, model = components

    def emit(msg):
        print(msg, flush=True)
        if on_event is not None:
            on_event(msg)
    history_path = Path(args.adapter) / 'history.json'
    history = json.loads(history_path.read_text()) if history_path.exists() else []
    if args.command == 'chat':
        if not args.prompt:
            print('Use --prompt to supply a question')
            return
        print(respond(tok,model,[{'role':'user','content':args.prompt}],
                      max_new_tokens=args.max_tokens))
        return
    if args.command == 'eval':
        print(json.dumps({x:evaluate(tok,model,x,args.eval_count) for x in ['val','test']},
                         ensure_ascii=False,indent=2))
        return
    val_before = evaluate(tok,model,'val',args.eval_count)
    emit('Initial validation: '+str(val_before))
    results = []
    for round_idx in range(args.rounds):
        if should_stop is not None and should_stop():
            emit('Stopped before round '+str(round_idx+1))
            break
        emit(f'Round {round_idx+1}/{args.rounds}: generating tasks...')
        # Verifier is external, but both the tasks and candidate answers come from the LLM.
        seen, correct = set(), set()
        for _ in range(args.proposals):
            p = propose(tok, model, args.temperature)
            if p is None or group(*p) != 'train':
                continue
            seen.add(p)
            if answer(tok,model,*p) == sum(p):
                correct.add(p)
        usable = seen if args.oracle_correction else correct
        event = {'round':round_idx+1, 'proposed_valid_unique':len(seen),
                 'self_solved_unique':len(correct), 'training_tasks':len(usable)}
        if not usable:
            event['status'] = 'no_verified_examples'
            results.append(event)
            history.append(event)
            history_path.parent.mkdir(parents=True, exist_ok=True)
            history_path.write_text(json.dumps(history,indent=2,ensure_ascii=False),encoding='utf-8')
            emit(str(event))
            continue
        # All weights in the base model remain frozen; keep snapshot of LoRA only.
        before = {name: p.detach().clone() for name,p in model.named_parameters()
                  if p.requires_grad}
        try:
            loss = finetune(tok, model,sorted(usable),args.steps,args.lr,args.batch_size,
                            args.seed+round_idx)
            val_after = evaluate(tok,model,'val',args.eval_count)
            accepted = val_after['correct'] > val_before['correct']
        except Exception:
            with torch.no_grad():
                for name,p in model.named_parameters():
                    if name in before:
                        p.copy_(before[name])
            raise
        event.update({'loss':loss,'before':val_before,'candidate':val_after,
                      'status':'accepted' if accepted else 'rejected'})
        if accepted:
            model.save_pretrained(args.adapter)
            val_before = val_after
        else:
            with torch.no_grad():
                for name,p in model.named_parameters():
                    if name in before:
                        p.copy_(before[name])
        history.append(event)
        history_path.write_text(json.dumps(history,indent=2,ensure_ascii=False),encoding='utf-8')
        results.append(event)
        emit(str(event))
    # Test data only evaluated after all accept/reject decisions.
    final = {'validation':val_before,'test':evaluate(tok,model,'test',args.eval_count),
             'rounds':results, 'adapter':args.adapter,'base':args.base}
    Path(args.report).parent.mkdir(parents=True,exist_ok=True)
    Path(args.report).write_text(json.dumps(final,ensure_ascii=False,indent=2),encoding='utf-8')
    emit(json.dumps(final,ensure_ascii=False,indent=2))
    return final


def main():
    p = argparse.ArgumentParser(description='LoRA self-improvement on a real pretrained LLM')
    p.add_argument('command', choices=['improve','eval','chat'])
    p.add_argument('--base',default=BASE)
    p.add_argument('--adapter',default='adapters/qwen_rsi')
    p.add_argument('--device',default='auto')
    p.add_argument('--prompt',default='')
    p.add_argument('--max-tokens',type=int,default=128)
    p.add_argument('--rounds',type=int,default=2)
    p.add_argument('--proposals',type=int,default=25)
    p.add_argument('--steps',type=int,default=20)
    p.add_argument('--batch-size',type=int,default=2)
    p.add_argument('--eval-count',type=int,default=24)
    p.add_argument('--temperature',type=float,default=0.9)
    p.add_argument('--lr',type=float,default=0.0002)
    p.add_argument('--seed',type=int,default=41)
    p.add_argument('--oracle-correction',action='store_true',
                   help='Assisted training: use verifier to correct failed attempts')
    p.add_argument('--report',default='reports/pretrained_rsi.json')
    args = p.parse_args()
    run(args)

if __name__ == '__main__':
    main()

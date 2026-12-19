"""Actual supervised gradient updates with replay, held-out guard, and rollback."""
import copy
import json
from pathlib import Path
import random
import time
import torch
from torch.nn import functional as F
from data import read_jsonl
from model import save_checkpoint
from tokenizer import batch,PAD
from train import evaluate


def adapt(model,feedback_path,training_path,validation_path,output,device,steps=120):
    if not 1 <= steps <= 2000:
        raise ValueError('피드백 학습 단계는 1~2000입니다.')
    feedback = read_jsonl(feedback_path)[-128:]
    replay = read_jsonl(training_path)
    guard = read_jsonl(validation_path)[:128]
    for row in feedback:
        batch([row],max_input=model.config.max_input,max_output=model.config.max_output)
    before_feedback = evaluate(model,feedback,device)
    before_guard = evaluate(model,guard,device)
    # Work on an isolated candidate. The active model is unchanged on failure.
    candidate = copy.deepcopy(model)
    optimizer = torch.optim.AdamW(candidate.parameters(),lr=2e-4,weight_decay=.01)
    rng = random.Random(83)
    start = time.perf_counter()
    for _ in range(steps):
        candidate.train()
        rows = rng.choices(feedback,k=8)+rng.choices(replay,k=16)
        x,y = batch(rows,device,candidate.config.max_input,candidate.config.max_output)
        optimizer.zero_grad(set_to_none=True)
        loss = F.cross_entropy(candidate(x).flatten(0,1),y.flatten(),ignore_index=PAD)
        if not torch.isfinite(loss):
            raise RuntimeError('비정상 손실: 피드백 학습을 중단했습니다. 기존 모델은 유지됩니다.')
        loss.backward()
        torch.nn.utils.clip_grad_norm_(candidate.parameters(),1.)
        optimizer.step()
    after_feedback = evaluate(candidate,feedback,device)
    after_guard = evaluate(candidate,guard,device)
    old_acc = before_feedback['exact_match']['all']['accuracy']
    new_acc = after_feedback['exact_match']['all']['accuracy']
    guard_drop = before_guard['exact_match']['all']['accuracy']-after_guard['exact_match']['all']['accuracy']
    improved = new_acc >= old_acc and after_feedback['loss_per_target_token'] < before_feedback['loss_per_target_token']
    # The latest correction must actually be reproduced before promotion.
    latest = evaluate(candidate,feedback[-1:],device)['exact_match']['all']['accuracy']==1.
    promoted = improved and latest and guard_drop <= .03
    delta = sum(float((a.detach()-b.detach()).square().sum()) for a,b in zip(candidate.parameters(),model.parameters()))**.5
    report = {'promoted':promoted,'steps':steps,'seconds':time.perf_counter()-start,
              'feedback_examples':len(feedback),'weight_change_l2':delta,
              'before_feedback_accuracy':old_acc,'after_feedback_accuracy':new_acc,
              'before_feedback_loss':before_feedback['loss_per_target_token'],
              'after_feedback_loss':after_feedback['loss_per_target_token'],
              'guard_accuracy_before':before_guard['exact_match']['all']['accuracy'],
              'guard_accuracy_after':after_guard['exact_match']['all']['accuracy'],
              'latest_correction_reproduced':latest,
              'rule':'latest feedback exact, feedback accuracy nondecreasing and loss decreases, guard drop <= 3 percentage points',
              'caution':'Feedback fit is not evidence of generalization. Repeated guard use may overfit the guard.'}
    output = Path(output)
    output.parent.mkdir(parents=True,exist_ok=True)
    if promoted:
        if output.is_file():
            import shutil
            shutil.copy2(output,output.with_suffix('.previous.pt'))
        save_checkpoint(output,candidate,{'adaptation':report})
        model.load_state_dict(candidate.state_dict())
    with output.with_suffix('.adaptation.jsonl').open('a',encoding='utf-8') as file:
        file.write(json.dumps(report,ensure_ascii=False)+'\n')
    model.eval()
    return report

"""No task solver or semantic rule parser is called when answering a prompt."""
import argparse
import json
from pathlib import Path
import time
import torch
from model import choose_device,load_checkpoint,count_parameters,synchronize
from tokenizer import input_tensor,decode,encode

ROOT = Path(__file__).parent
HELP = '''일반 입력은 신경망이 예측합니다. 아직 자유 대화용 모델은 아닙니다.
예시:
  기억: A=3; B=7; C=1. 질문: B의 값?
  순서를 뒤집어: 1 2 3
  예시: A->2; B->5; C->8; D->1. 적용: A C B
  관계: A>B; B>C; C>D. 시작: A. 2번 이동하면?

학습/관리 명령:
  /correct 정답       방금 질문에 대한 정답을 학습 목록에 저장
  /teach 질문 => 정답  새 학습 예시를 저장 (구분자는 공백 포함 =>)
  /learn 120          저장한 예시로 실제 가중치 업데이트, 재학습·망각 검사
  /steps 3            내부 반복 횟수 1~16 변경 (늘려도 좋아진다는 보장 없음)
  /status             모델·장치·피드백 수 확인
  /help               도움말
  /exit               종료

저장만으로 학습되지는 않습니다. /learn에서 역전파가 일어납니다.
검사를 통과한 가중치만 user_model.pt로 저장하며 다음 실행에서 자동으로 읽습니다.
예측 확률은 진실 확률이 아닙니다. 이 모델에는 사실 검증 기능이 없습니다.'''


@torch.no_grad()
def predict(model,text,device,steps=None):
    model.eval()
    x = input_tensor(text,model.config.max_input,device)
    synchronize(device)
    start = time.perf_counter()
    logits,trace = model(x,steps=steps,return_trace=True)
    ids = logits[0].argmax(-1).cpu().tolist()
    answer = decode(ids)
    synchronize(device)
    return {'answer':answer,'status':'prediction' if answer and '\ufffd' not in answer else 'invalid_output',
            'milliseconds':1000*(time.perf_counter()-start),'input_bytes':len(text.encode('utf-8')),
            'internal_iterations':steps or model.config.steps,'state_changes':trace}


def append_feedback(path,text,target,config):
    encode(text,config.max_input)
    encode(target,config.max_output+1)
    path = Path(path)
    path.parent.mkdir(parents=True,exist_ok=True)
    # Ignore exact duplicate examples; contradictory labels are rejected.
    if path.exists():
        for line in path.read_text(encoding='utf-8').splitlines():
            row = json.loads(line)
            if row['input']==text:
                if row['target']==target:
                    return False
                raise ValueError('같은 질문에 다른 정답이 이미 저장되어 있습니다. feedback.jsonl을 검토하세요.')
    with path.open('a',encoding='utf-8') as file:
        file.write(json.dumps({'input':text,'target':target,'task':'user'},ensure_ascii=False)+'\n')
    return True


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--device',default='auto')
    parser.add_argument('--checkpoint')
    parser.add_argument('--ask')
    args = parser.parse_args()
    torch.set_num_threads(2)
    device = choose_device(args.device)
    user = ROOT/'checkpoints/user_model.pt'
    path = Path(args.checkpoint) if args.checkpoint else user if user.is_file() else ROOT/'checkpoints/loop.pt'
    if not path.is_file():
        raise SystemExit('체크포인트가 없습니다. bash train_mac.sh를 먼저 실행하세요.')
    model,_ = load_checkpoint(path,device)
    steps = model.config.steps
    if args.ask:
        print(json.dumps(predict(model,args.ask,device,steps),ensure_ascii=False,indent=2))
        return
    print(f'LoopMind | {count_parameters(model):,} parameters | {device} | {path.name}')
    print(HELP)
    feedback = ROOT/'user_data/feedback.jsonl'
    previous = None
    while True:
        try:
            text = input('\n질문 또는 /명령> ').strip()
            if not text:
                continue
            if text in ('/exit','종료'):
                break
            if text == '/help':
                print(HELP); continue
            if text == '/status':
                count = len(feedback.read_text(encoding='utf-8').splitlines()) if feedback.exists() else 0
                print(f'device={device}, steps={steps}, pending/stored examples={count}, active={path.name}'); continue
            if text.startswith('/steps '):
                value = int(text.split()[1])
                if not 1<=value<=16:
                    raise ValueError('반복 횟수는 1~16입니다.')
                steps=value
                print('반복 횟수:',steps); continue
            if text.startswith('/correct '):
                if previous is None:
                    raise ValueError('먼저 질문을 입력하세요.')
                added = append_feedback(feedback,previous,text[len('/correct '):].strip(),model.config)
                print('예시 저장됨. /learn으로 학습하세요.' if added else '이미 저장된 예시입니다.'); continue
            if text.startswith('/teach '):
                parts = text[len('/teach '):].split(' => ',1)
                if len(parts)!=2:
                    raise ValueError('/teach 질문 => 정답 형식으로 입력하세요.')
                added = append_feedback(feedback,*[v.strip() for v in parts],model.config)
                print('예시 저장됨. /learn으로 학습하세요.' if added else '이미 저장된 예시입니다.'); continue
            if text.startswith('/learn'):
                if not feedback.is_file():
                    raise ValueError('저장된 피드백이 없습니다.')
                from adapt import adapt
                parts = text.split()
                if parts[0]!='/learn' or len(parts)>2:
                    raise ValueError('/learn 120 형식으로 입력하세요.')
                count = int(parts[1]) if len(parts)==2 else 120
                print('학습 중: 가중치 업데이트 → 피드백 재현 검사 → 기존 검증 성능 검사',flush=True)
                result = adapt(model,feedback,ROOT/'data/train.jsonl',ROOT/'data/validation.jsonl',user,device,count)
                if result['promoted']:
                    path=user
                print(json.dumps(result,ensure_ascii=False,indent=2))
                print('새 가중치를 저장했습니다.' if result['promoted'] else '검사 기준 미달: 기존 모델을 유지합니다. 피드백 예시는 보관됩니다.')
                continue
            if text.startswith('/'):
                raise ValueError('지원하지 않는 관리 명령입니다. /help를 입력하세요.')
            result = predict(model,text,device,steps)
            previous=text
            if result['status']=='prediction':
                print('모델 예측:',result['answer'])
            else:
                print('유효한 답을 생성하지 못했습니다. /correct 정답으로 알려줄 수 있습니다.')
            print(f"{result['milliseconds']:.1f} ms · 예측이며 검증된 사실이 아닙니다.")
        except (EOFError,KeyboardInterrupt):
            print('\n종료합니다.'); break
        except (ValueError,FileNotFoundError) as exc:
            print('오류:',exc)


if __name__ == '__main__':
    main()

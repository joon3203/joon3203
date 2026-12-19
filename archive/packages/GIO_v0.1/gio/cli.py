"""Restricted Korean/English command interface. No LLM and no eval/exec."""
import argparse
import json
import math
from pathlib import Path
import re
import torch
from core import GeometricProposal, points, rotation, solve_analogy

NUMBER = r'[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?'
HELP = '''지원하는 명령 (좌표 목록은 JSON):
  회전 90도 [[1,0],[0,1]]
  회전 -45도 [[1,0]]
  이동 2 -1 [[0,0],[1,1]]
  확대 2배 [[1,2],[3,4]]
  반사 x축 [[1,2],[3,4]]
  거리 [[0,0],[3,4]]
  유추 {"A":[[0,0],[1,0],[0,1]],"B":[[2,1],[2,2],[1,1]],"C":[[2,0],[0,2]]}
위 형식 끝에 '해줘', '해주세요', '계산해줘'를 붙일 수 있습니다.
회전은 원점 기준 반시계 방향, 확대/반사는 원점 기준입니다.
점 순서는 대응 관계입니다. 자유 대화·상식 질의는 지원하지 않습니다.
종료: 종료 / exit'''


def parse(text):
    text = text.strip()
    if text in ('도움말', 'help', '?'):
        return {'op': 'help'}
    start = min([i for i in (text.find('['), text.find('{')) if i >= 0], default=-1)
    if start < 0:
        raise ValueError('명령을 이해하지 못했습니다. 도움말을 입력하세요.')
    prefix = text[:start].strip()
    try:
        value, end = json.JSONDecoder().raw_decode(text[start:])
    except json.JSONDecodeError as exc:
        raise ValueError('좌표/문제 JSON 형식을 확인하세요.') from exc
    tail = text[start+end:].strip()
    if tail not in ('', '해줘', '해주세요', '계산해줘'):
        raise ValueError('지원하지 않는 추가 지시입니다. 여러 명령은 한 줄씩 입력하세요.')
    if prefix in ('유추', 'analogy'):
        if not isinstance(value, dict) or set(value) != {'A','B','C'}:
            raise ValueError('유추에는 A, B, C 좌표가 정확히 필요합니다.')
        return {'op':'analogy', **value}
    patterns = [
        ('rotate', rf'(?:회전|rotate)\s+({NUMBER})\s*(?:도)?'),
        ('scale', rf'(?:확대|scale)\s+({NUMBER})\s*(?:배)?'),
        ('translate', rf'(?:이동|translate)\s+({NUMBER})\s+({NUMBER})'),
        ('reflect', r'(?:반사|reflect)\s+(x|y)(?:축)?'),
        ('distance', r'(?:거리|distance)')]
    for op, pattern in patterns:
        match = re.fullmatch(pattern, prefix)
        if match:
            return {'op':op, 'args':match.groups(), 'points':value}
    raise ValueError('지원하지 않는 명령입니다. 도움말을 입력하세요.')


class Assistant:
    def __init__(self, checkpoint=None):
        self.model = None
        self.checkpoint = Path(checkpoint or Path(__file__).with_name('checkpoint.pt'))

    def answer(self, text):
        if len(text) > 200000:
            return {'status':'abstained', 'answer':'입력이 너무 깁니다.'}
        try:
            task = parse(text)
            op = task['op']
            if op == 'help':
                return {'status':'help', 'answer':HELP}
            if op == 'analogy':
                if self.model is None:
                    if not self.checkpoint.is_file():
                        raise ValueError('학습 체크포인트가 없습니다. python train.py를 먼저 실행하세요.')
                    self.model = GeometricProposal()
                    self.model.load_state_dict(torch.load(self.checkpoint, map_location='cpu', weights_only=True)['state_dict'])
                    self.model.eval()
                return solve_analogy(self.model, task['A'], task['B'], task['C'])
            x = points(task['points'])
            args = task['args']
            matrix = torch.eye(2, dtype=torch.float64)
            shift = torch.zeros(2, dtype=torch.float64)
            if op == 'rotate':
                angle = float(args[0])
                if not math.isfinite(angle) or abs(angle) > 1e6:
                    raise ValueError('각도는 유한한 수이며 절댓값 1e6 이하여야 합니다.')
                matrix = rotation(torch.tensor(math.radians(angle), dtype=torch.float64))
            elif op == 'translate':
                shift = points([[float(v) for v in args]])[0]
            elif op == 'scale':
                scale = float(args[0])
                if not math.isfinite(scale) or not 0 < scale <= 1e6:
                    raise ValueError('확대 배율은 0보다 크고 1e6 이하여야 합니다.')
                matrix *= scale
            elif op == 'reflect':
                matrix[1 if args[0] == 'x' else 0, 1 if args[0] == 'x' else 0] = -1
            elif op == 'distance':
                if len(x) != 2:
                    raise ValueError('거리에는 점이 정확히 2개 필요합니다.')
                return {'status':'computed', 'answer':'두 점 사이의 유클리드 거리입니다.', 'distance':float((x[0]-x[1]).norm())}
            result = x @ matrix.T + shift
            return {'status':'computed', 'answer':'명시된 기하학 연산을 계산했습니다.', 'points':result.tolist(),
                    'method':'직접 계산; 이 명령에는 학습 모델을 사용하지 않음'}
        except (ValueError, TypeError, KeyError, OverflowError) as exc:
            return {'status':'abstained', 'answer':str(exc)}


def main():
    parser = argparse.ArgumentParser(description='GIO 기하학 추론 프로토타입')
    parser.add_argument('--ask')
    parser.add_argument('--checkpoint')
    args = parser.parse_args()
    torch.set_num_threads(1)
    assistant = Assistant(args.checkpoint)
    if args.ask:
        print(json.dumps(assistant.answer(args.ask), ensure_ascii=False, indent=2))
        return
    print(HELP)
    while True:
        try:
            text = input('\n사용자> ')
        except (EOFError, KeyboardInterrupt):
            break
        if text.strip() in ('종료', 'exit', 'quit'):
            break
        print(json.dumps(assistant.answer(text), ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()

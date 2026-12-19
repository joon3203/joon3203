#!/bin/bash
# RecursiveLM browser launcher for macOS; can also run as: bash start.command
set -u
cd "$(dirname "$0")" || exit 1
export PYTHONUNBUFFERED=1
PORT=8766
URL="http://127.0.0.1:$PORT"

print_error() {
  echo ''
  echo 'RecursiveLM을 시작하지 못했습니다.'
  echo "원인: $1"
  echo '이 창에 표시된 메시지를 보내주면 정확하게 수정할 수 있습니다.'
  echo '창을 닫으려면 Enter 키를 누르세요.'
  read -r _ || true
  exit 1
}

# If a local server already serves the UI, reuse it instead of conflicting.
RUNNING_HEALTH="$(/usr/bin/curl --silent --fail --max-time 2 "$URL/api/health" 2>/dev/null || true)"
if echo "$RUNNING_HEALTH" | /usr/bin/grep -q '"version": "0.6"'; then
  echo "RecursiveLM v0.6가 이미 실행 중입니다: $URL"
  /usr/bin/open "$URL"
  exit 0
fi
if [ -n "$RUNNING_HEALTH" ]; then
  print_error '이전 RecursiveLM 서버가 이미 실행 중입니다. 기존에 실행한 터미널 창에서 Control+C로 종료한 뒤 다시 실행하세요.'
fi

echo '========================================='
echo ' RecursiveLM — 맥에서 자동 실행'
echo '========================================='
echo ''

if [ ! -x .venv/bin/python ]; then
  PYTHON_BIN=''
  for candidate in python3.12 python3.13 python3.14 python3.15 python3; do
    if command -v "$candidate" >/dev/null 2>&1; then
      PYTHON_BIN="$(command -v "$candidate")"
      break
    fi
  done
  if [ -z "$PYTHON_BIN" ]; then
    print_error 'Python 3이 없습니다. python.org에서 Python 3.12를 설치하세요.'
  fi
  echo "사용할 Python: $PYTHON_BIN"
  "$PYTHON_BIN" -m venv .venv || print_error '가상환경 생성 실패'
fi

if ! .venv/bin/python -c 'import torch, transformers, peft, safetensors' >/dev/null 2>&1; then
  echo 'AI 실행 패키지를 설치 중입니다. 첫 실행에서는 인터넷이 필요합니다.'
  .venv/bin/python -m pip install -r requirements-pretrained.txt || print_error '패키지 설치 실패 — 인터넷 연결과 Python 버전을 확인하세요.'
fi

echo '웹 대시보드를 엽니다...'
.venv/bin/python web_app.py --open
code=$?
if [ "$code" -ne 0 ]; then
  print_error "웹 서버가 종료되었습니다 (종료 코드 $code, 포트 $PORT)"
fi

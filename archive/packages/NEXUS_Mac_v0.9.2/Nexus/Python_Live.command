#!/bin/bash
set -e
cd "$(dirname "$0")"
trap 'echo "설치 또는 실행 실패. NEXUS_Live.html 파일은 단독으로 실행할 수 있습니다."; read -r -p "Enter"' ERR
if [ ! -x .venv-live/bin/python ]; then
  if command -v python3.12 >/dev/null; then python3.12 -m venv .venv-live
  else python3 -m venv .venv-live
  fi
fi
py=.venv-live/bin/python
if ! "$py" -c 'import cv2, scipy, numpy' 2>/dev/null; then
  "$py" -m pip install -r requirements-live.txt
fi
"$py" live.py

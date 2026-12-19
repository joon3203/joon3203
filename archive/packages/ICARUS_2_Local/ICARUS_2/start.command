#!/bin/bash
set -e
cd "$(dirname "$0")"
python3 -c 'import sys;assert sys.version_info >= (3,10)' || { echo 'Python 3.10 이상 필요';exit 1; }
[ -x .venv/bin/python ] || python3 -m venv .venv
py=.venv/bin/python
"$py" -c 'import numpy' 2>/dev/null || "$py" -m pip install numpy
read -r -p '블라인드 대결 Enter / 자동 평가 1 : ' mode
read -r -p 'NumPy Enter / PyTorch MPS 설치 및 실행 2 : ' backend
if [ "$backend" = 2 ]; then
 "$py" -c 'import torch' 2>/dev/null || "$py" -m pip install torch
 export IC_ENGINE=auto
fi
read -r -p '기본 구글 데이터 Enter / 직접 입력할 CSV 경로 : ' path
[ -n "$path" ] || path=GOOG.csv
if [ "$mode" = 1 ];then exec "$py" run.py auto "$path";fi
exec "$py" run.py play "$path"

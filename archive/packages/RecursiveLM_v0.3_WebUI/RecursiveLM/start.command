#!/bin/bash
cd "$(dirname "$0")" || exit 1
export PYTHONUNBUFFERED=1

if [ ! -x .venv/bin/python ]; then
    if command -v python3.12 >/dev/null 2>&1; then
        python3.12 -m venv .venv
    elif command -v python3.13 >/dev/null 2>&1; then
        python3.13 -m venv .venv
    elif command -v python3 >/dev/null 2>&1; then
        python3 -m venv .venv
    else
        echo "Python 3 설치가 필요합니다."; read -r; exit 1
    fi
fi

# Start immediately if the same dependencies are already installed.
if ! .venv/bin/python -c 'import torch, transformers, peft, safetensors' >/dev/null 2>&1; then
    echo "첫 실행: AI 구동에 필요한 라이브러리를 설치합니다."
    .venv/bin/python -m pip install -r requirements-pretrained.txt || {
        echo "설치에 실패했습니다. 네트워크와 Python 버전을 확인하세요."; read -r; exit 1;
    }
fi
.venv/bin/python web_app.py --open
code=$?
if [ "$code" -ne 0 ]; then
    echo "서버가 열리지 않았습니다. 이미 실행 중인지 확인하세요. (기본 포트 8766)"
    read -r
fi

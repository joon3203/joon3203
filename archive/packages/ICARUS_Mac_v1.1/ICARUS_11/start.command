#!/bin/bash
set -e
cd "$(dirname "$0")"
echo 'ICARUS / 모의 전용 · 실주문 분리'
read -r -p '토스 모의 연결은 1, 데모는 Enter : ' mode
if [ "$mode" != 1 ]; then exec python3 app.py --demo; fi
python3 -c 'import sys; assert sys.version_info >= (3,10)' || { echo 'Python 3.10 이상 필요'; exit 1; }
[ -x .venv/bin/python ] || python3 -m venv .venv
.venv/bin/python -m pip install --disable-pip-version-check 'websockets==16.0'
exec .venv/bin/python app.py --paper

#!/bin/bash
set -e
cd "$(dirname "$0")"
echo 'ICARUS 2.1 • 모의 전용'
read -r -p 'Enter 데모 / 1 토스+로컬 / 2 토스+선택 기능 : ' mode
python3 -c 'import sys;assert sys.version_info >= (3,10)' || { echo 'Python 3.10 이상 필요';exit 1; }
[ -x .venv/bin/python ] || python3 -m venv .venv
py=.venv/bin/python
"$py" -c 'import numpy' 2>/dev/null || "$py" -m pip install numpy
case "$mode" in
1|2) "$py" -c 'import websockets;assert websockets.__version__=="16.0"' 2>/dev/null || "$py" -m pip install websockets==16.0
if [ "$mode" = 1 ];then exec "$py" app.py --quick;else exec "$py" app.py --paper;fi ;;
*) exec "$py" app.py --demo ;;
esac

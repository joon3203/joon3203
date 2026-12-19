#!/bin/bash
set -eu
cd "$(dirname "$0")"
if [ "$(uname -s)" != "Darwin" ]; then echo "macOS 전용 실행기입니다."; exit 1; fi
if [ ! -x .venv/bin/python ]; then
  if command -v python3.12 >/dev/null; then python3.12 -m venv .venv
  else python3 -m venv .venv
  fi
fi
py=.venv/bin/python
if ! "$py" -c 'import Quartz,AppKit,cv2,numpy' 2>/dev/null; then
  "$py" -m pip install -r requirements.txt
fi
case "${1:-menu}" in
 menu)
   echo '1. 내전 미리보기  2. 내전 우클릭  3. 혼자 봇 미리보기  4. 혼자 봇 우클릭  5. 진단'
   read -r -p '선택 > ' mode ;;
 *) mode="$1";;
esac
case "$mode" in
 1) "$py" nexus_mac.py --roster roster.txt --preview ;;
 2) "$py" nexus_mac.py --roster roster.txt --control ;;
 3) "$py" nexus_mac.py --preview ;;
 4) "$py" nexus_mac.py --control ;;
 5) "$py" -m unittest -v && "$py" diagnose.py ;;
 *) echo '1~5 중 하나를 선택하세요.'; exit 1 ;;
esac

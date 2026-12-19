#!/bin/bash
set -e
cd "$(dirname "$0")"
trap 'echo "실행 실패. NEXUS_Arena.html을 직접 열면 별도 설치 없이 자동 대전이 시작됩니다."; read -r -p "Enter"' ERR
if [ ! -x .venv-arena/bin/python ]; then
  if command -v python3.12 >/dev/null; then python3.12 -m venv .venv-arena
  else python3 -m venv .venv-arena
  fi
fi
py=.venv-arena/bin/python
if ! "$py" -c 'import playwright.sync_api' 2>/dev/null; then
  "$py" -m pip install 'playwright>=1.45,<2'
fi
"$py" -m playwright install chromium
"$py" arena_driver.py --games 3 --out matches

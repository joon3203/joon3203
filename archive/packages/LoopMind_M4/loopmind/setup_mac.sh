#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$(uname -s)" != Darwin ]; then
  echo '이 설치기는 Apple Silicon macOS용입니다. 다른 환경에서는 Python 3.12 가상환경을 사용하세요.'
  exit 1
fi
if [ ! -x /opt/homebrew/bin/python3.12 ]; then
  if [ ! -x /opt/homebrew/bin/brew ]; then
    echo 'ARM64 Homebrew가 없습니다. https://brew.sh 에서 설치한 뒤 다시 실행하세요.'
    exit 1
  fi
  /usr/bin/arch -arm64 /opt/homebrew/bin/brew install python@3.12
fi
/usr/bin/arch -arm64 /opt/homebrew/bin/python3.12 -m venv .venv-m4
.venv-m4/bin/python -c 'import platform,sys; assert platform.machine()=="arm64" and sys.version_info[:2]==(3,12), "Python 3.12 ARM64가 필요합니다."'
.venv-m4/bin/python -m pip --isolated install --index-url https://pypi.org/simple --upgrade pip
.venv-m4/bin/python -m pip --isolated install --index-url https://pypi.org/simple -r requirements.txt
.venv-m4/bin/python doctor.py
echo '설치 완료. 실행: bash start.sh'

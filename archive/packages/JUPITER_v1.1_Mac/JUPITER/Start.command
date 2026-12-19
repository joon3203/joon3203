#!/bin/bash
set -e
cd "$(dirname "$0")"
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export HF_HUB_DISABLE_TELEMETRY=1
PY="${JUPITER_PYTHON:-python3}"
if [ -z "${JUPITER_PYTHON:-}" ] && command -v python3.12 >/dev/null; then PY=python3.12; fi
if ! "$PY" -c 'import sys;assert sys.version_info >= (3,9)' 2>/dev/null; then
    echo "Python 3.12 arm64를 설치한 뒤 다시 실행해줘."; exit 1
fi
V=".voice/bin/python"
setup_voice() {
    if [ ! -x "$V" ]; then "$PY" -m venv .voice || return 1; fi
    if ! "$V" -c 'import mlx_whisper, huggingface_hub' 2>/dev/null; then
        echo "음성 엔진 설치 중 · 첫 실행에 인터넷 필요"
        "$V" -m pip install 'mlx-whisper==0.4.3' || return 1
    fi
    "$V" voice.py || return 1
}
if [ "${JUPITER_VOICE:-1}" != 0 ] && "$PY" -c 'import platform;assert platform.system()=="Darwin" and platform.machine()=="arm64"' 2>/dev/null; then
    if setup_voice; then
        export JUPITER_VOICE=1
        exec "$V" dashboard.py
    fi
    echo "음성 설치 실패 · 인터넷과 디스크 공간을 확인해줘."
fi
echo "텍스트 모드로 시작해. 음성은 Apple Silicon 네이티브 Python이 필요해."
export JUPITER_VOICE=0
exec "$PY" dashboard.py

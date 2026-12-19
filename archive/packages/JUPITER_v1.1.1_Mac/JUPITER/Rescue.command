#!/bin/bash
set -e
cd "$(dirname "$0")"
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export HF_HUB_DISABLE_TELEMETRY=1 JUPITER_ENGINE=cpu JUPITER_VOICE=1
PY="${JUPITER_PYTHON:-python3}"
if [ -z "${JUPITER_PYTHON:-}" ] && command -v python3.12 >/dev/null; then PY=python3.12; fi
V=.cpu/bin/python
if [ ! -x "$V" ]; then "$PY" -m venv .cpu; fi
if ! "$V" -c 'import faster_whisper' 2>/dev/null; then
    echo '독립 CPU 음성 엔진 설치 중 · 인터넷 연결 필요'
    "$V" -m pip install 'faster-whisper>=1.1,<2'
fi
exec "$V" dashboard.py

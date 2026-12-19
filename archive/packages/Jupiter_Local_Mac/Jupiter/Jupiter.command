#!/bin/zsh
cd "${0:A:h}"
export HF_HUB_OFFLINE=1
export HF_HUB_DISABLE_TELEMETRY=1
"$HOME/local-llm/bin/python" -u jupiter.py || { echo '실행 오류입니다. 위 메시지를 확인하세요.'; read -k 1; }

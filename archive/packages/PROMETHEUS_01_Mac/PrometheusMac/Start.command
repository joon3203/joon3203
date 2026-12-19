#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
trap 'echo "중단됨. 위 오류를 확인하세요. 완료된 실험은 남아 있습니다."' ERR
if [[ "$(uname -m)" != arm64 || "$(uname -s)" != Darwin ]]; then echo "Apple Silicon 맥에서 실행하세요."; exit 1; fi
if [[ ! -x .venv/bin/python ]]; then
  if command -v python3.12 >/dev/null; then python3.12 -m venv .venv; else python3 -m venv .venv; fi
fi
py=.venv/bin/python
if [[ ! -f .venv/ready ]]; then
  "$py" -m pip install 'mlx==0.32.5' 'mlx-lm==0.32.2' 'transformers==5.27.1' 'huggingface-hub==2.8.0'
  "$py" score.py check
  "$py" run.py --smoke
  touch .venv/ready
fi
caffeinate -i "$py" -u run.py 2>&1 | tee -a experiment.log
open -a TextEdit results/REPORT.md

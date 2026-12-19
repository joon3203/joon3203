#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ ! -x .venv-m4/bin/python ] || ! .venv-m4/bin/python -c 'import torch' >/dev/null 2>&1; then
  bash setup_mac.sh
fi
# Existing fixed data are retained so comparisons use identical examples.
if [ ! -f data/train.jsonl ]; then
  .venv-m4/bin/python data.py
fi
.venv-m4/bin/python train.py --kind loop --steps 4800 --batch-size 32 --device auto --output checkpoints/loop.pt "$@"

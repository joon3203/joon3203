#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ ! -x .venv-m4/bin/python ] || ! .venv-m4/bin/python -c 'import torch' >/dev/null 2>&1; then
  bash setup_mac.sh
fi
exec .venv-m4/bin/python chat.py "$@"

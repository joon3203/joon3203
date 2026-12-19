#!/bin/zsh
set -eu
cd "${0:A:h}"
export HF_HUB_DISABLE_TELEMETRY=1
export HF_HUB_DISABLE_XET=1
export TOKENIZERS_PARALLELISM=false
V="$HOME/.jupiter-q38-27b"
P="$V/bin/python"
if [[ "$(uname -m)" != arm64 ]]; then echo "Apple Silicon 네이티브 터미널을 사용하세요."; exit 1; fi
if [[ ! -x "$P" ]]; then
 base="$HOME/local-llm/bin/python"
 if [[ ! -x "$base" ]]; then base="$(command -v python3)"; fi
 "$base" -m venv "$V"
fi
if [[ ! -f "$V/ready" ]]; then
 export HF_HUB_OFFLINE=0
 "$P" -m pip install -U pip
 "$P" -m pip install -U 'mlx-vlm>=0.6.8' huggingface-hub
 "$P" -u prepare.py
 touch "$V/ready"
fi
export HF_HUB_OFFLINE=1
exec "$P" -u jupiter.py

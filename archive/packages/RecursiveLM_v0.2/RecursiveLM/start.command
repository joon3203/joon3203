#!/bin/bash
set -e
cd "$(dirname "$0")"
if [ ! -d .venv ]; then
  python3 -m venv .venv
fi
source .venv/bin/activate
pip install -r requirements.txt
printf '\nRecursiveLM — from-scratch GPT demo\n'
python rsi_lm.py eval --model checkpoints/demo.pt
printf '\nTry your own model: python rsi_lm.py init --model checkpoints/new.pt --steps 800\n'
printf 'For the 0.5B conversational LLM: pip install -r requirements-pretrained.txt\n'
printf 'Then run: python pretrained_rsi.py improve --rounds 2\n'

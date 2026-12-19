#!/bin/bash
set -e
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if [ ! -x .venv/bin/python ]; then python3 -m venv .venv; fi
if ! .venv/bin/python -c 'import rumps' 2>/dev/null; then
    .venv/bin/python -m pip install 'rumps==0.4.0' || exec python3 jupiter.py
fi
.venv/bin/python menu.py || exec python3 jupiter.py

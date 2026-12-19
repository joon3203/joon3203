#!/bin/bash
set -e
cd "$(dirname "$0")"
if [ ! -d ".venv" ]; then python3 -m venv .venv; fi
".venv/bin/python" -m pip install -q -r requirements.txt
".venv/bin/python" server.py

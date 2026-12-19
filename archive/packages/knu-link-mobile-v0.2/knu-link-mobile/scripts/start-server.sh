#!/bin/bash
set -e
cd "$(dirname "$0")/../server"
python3 -m pip install -r requirements.txt
python3 server.py --host 0.0.0.0 --port 8765

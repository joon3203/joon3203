#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
python3 -m unittest -v
python3 pump_scanner.py demo --symbol FANC --date 2026-10-26

#!/usr/bin/env bash
# Smoke test, requires Godot 4.x binary to already be installed.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if command -v godot >/dev/null; then CMD=godot
elif command -v godot4 >/dev/null; then CMD=godot4
else
  echo 'ERROR: Godot 4.x CLI not installed or not in PATH.' >&2
  echo 'Install Godot 4.3+ and run: godot --headless --path "$PWD" --editor --quit' >&2
  exit 127
fi
printf 'Using %s\n' "$CMD"
"$CMD" --version
"$CMD" --headless --path "$ROOT" --editor --quit
"$CMD" --headless --path "$ROOT" --quit-after 120
printf 'PASS: engine import and short scene smoke test. Full playthrough still required.\n'

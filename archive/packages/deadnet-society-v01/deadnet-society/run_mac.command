#!/bin/bash
cd "$(dirname "$0")" || exit 1
printf '\n  DEADNET SOCIETY LAB 0.1\n  -------------------------\n'
echo '1) Open interactive dashboard'
echo '2) Run offline baseline (12 agents, 15 days)'
echo '3) Run actual local AI simulation (requires Ollama + qwen3:4b)'
read -r -p 'Choose 1/2/3: ' choice
case "$choice" in
  1) open viewer.html ;;
  2) python3 society.py --mode rules --agents 12 --days 15 --out results/my_rules.json;open viewer.html ;;
  3) python3 society.py --mode ollama --model qwen3:4b --agents 6 --days 3 --out results/my_ai.json;open viewer.html ;;
  *) echo 'Invalid choice' ;;
esac
printf '\nPress Enter to close...';read -r _

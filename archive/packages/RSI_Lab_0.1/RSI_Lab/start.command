#!/bin/bash
cd "$(dirname "$0")" || exit 1
printf '\n============================\n   RSI LAB — 자기개선 AI\n============================\n'
printf '1) 초기화\n2) 데모로 자기개선 실행 (3회)\n3) Ollama 모델로 자기개선 실행 (5회)\n4) 현재 실험 결과\n5) 감사 데이터 테스트\n6) HTML 실험 보고서 열기\n선택 [1-6]: '
read -r choice
case "$choice" in
  1) python3 rsi.py init ;;
  2) python3 rsi.py run --mode demo --steps 3 ;;
  3) python3 rsi.py run --mode ollama --model qwen2.5-coder:7b --steps 5 ;;
  4) python3 rsi.py status ;;
  5) python3 rsi.py audit ;;
  6) python3 rsi.py report && open workspace/report.html ;;
  *) printf '유효하지 않은 선택입니다.\n' ;;
esac
printf '\n종료하려면 Enter를 누르세요.'
read -r _

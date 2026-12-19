#!/bin/bash
set -e
cd "$(dirname "$0")"
python3 -m pip install -r requirements.txt
printf '\nKNU LINK 테스트 서버: 같은 Wi-Fi에 있는 휴대폰만 접속하세요.\n'
printf 'Mac의 IP 확인: ipconfig getifaddr en0\n\n'
python3 server.py --host 0.0.0.0 --port 8765

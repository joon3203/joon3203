#!/bin/bash
set -e
cd "$(dirname "$0")"
if [ ! -x .voice/bin/python ]; then echo "먼저 bash Start.command로 음성 엔진을 설치해줘."; exit 1; fi
.voice/bin/python - <<'PY'
import subprocess,tempfile,wave,time
from pathlib import Path
import voice
print('모델 로딩 및 준비 검사 중…')
voice.prepare()
if voice.STATUS!='ready': raise SystemExit('음성 모델을 준비하지 못했어. Start.command를 다시 실행해줘.')
print('모델 로딩 성공')
voices=subprocess.check_output(['/usr/bin/say','-v','?'],text=True).splitlines()
korean=[v.split('ko_KR')[0].strip() for v in voices if 'ko_KR' in v]
if not korean: raise SystemExit('한국어 시스템 음성이 없어 합성 음성 시험은 생략했어. 대시보드 마이크로 테스트해줘.')
with tempfile.TemporaryDirectory() as temp:
    f=Path(temp)/'test.aiff'
    w=f.with_suffix('.wav')
    subprocess.run(['/usr/bin/say','-v',korean[0],'-o',str(f),'주피터, 계산기 열어 줘'],check=True)
    subprocess.run(['/usr/bin/afconvert','-f','WAVE','-d','LEI16@16000','-c','1',str(f),str(w)],check=True)
    with wave.open(str(w)) as stream:data=stream.readframes(stream.getnframes())
    start=time.monotonic()
    r=voice.decode(data)
    print('인식 원문',r['raw'])
    print('명령 초안',r['command'])
    print('인식 시간 %.2f초'%(time.monotonic()-start))
    print('기대 명령과 일치' if r['command']=='계산기 열어' else '기대 명령과 다름 · 원문을 확인해줘.')
PY

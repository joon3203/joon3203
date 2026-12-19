"""Finder control panel. Daily jobs run independently and never import the order server."""
import fcntl
import plistlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

import creds, ai, codex_cli

BASE=Path(__file__).resolve().parent
DATA=BASE/'daily'
LOG=DATA/'auto.log'
CONFIG=DATA/'preferences.json'
PLIST=Path.home()/'Library'/'LaunchAgents'/(creds.LABEL+'.plist')


def script(source,*args):
    p=subprocess.run(['/usr/bin/osascript','-',*args],input='on run argv\n'+source+'\nend run',
                     text=True,capture_output=True)
    if p.returncode:
        if '-128' in p.stderr: return ''
        raise RuntimeError('macOS dialog')
    return p.stdout.strip()


def tell(message):
    script('display dialog (item 1 of argv) with title "ICARUS 2.9.1" buttons {"확인"} default button 1',message)


def choose(title,options):
    return script('''set opts to items 2 thru -1 of argv
set picked to choose from list opts with title "ICARUS 2.9.1" with prompt (item 1 of argv) OK button name "선택" cancel button name "닫기"
if picked is false then return ""
return item 1 of picked''',title,*options)


def ask(title,hidden=True):
    return script('return text returned of (display dialog (item 1 of argv) with title "ICARUS 2.9.1" default answer ""'+
                  (' with hidden answer' if hidden else '')+')',title)


def running():
    with (DATA/'run.lock').open('a') as f:
        try: fcntl.flock(f,fcntl.LOCK_EX|fcntl.LOCK_NB)
        except BlockingIOError: return True
    return False


def launch(flags):
    if running(): return tell('이미 분석 중입니다. 진행 기록을 확인하세요.')
    if ai.settings()['mode']=='codex' and not codex_cli.connected():
        if not choose('Codex 로그인이 필요합니다. 로그인하려면 닫기를 누르고 첫 메뉴를 선택하세요.', ['정량 분석만 계속']): return
    if '--auto' in flags and not creds.saved(): return tell('먼저 토스 키를 등록하세요.')
    with LOG.open('ab') as out:
        subprocess.Popen(['/usr/bin/caffeinate','-is',sys.executable,str(BASE/'daily.py'),*flags,'--quiet'],
                         cwd=BASE,stdin=subprocess.DEVNULL,stdout=out,stderr=out,start_new_session=True)
    tell('백그라운드 분석을 시작했습니다. 앱을 닫아도 계속됩니다. 완료 후 결과 열기를 선택하세요.')


def connect_codex():
    if running(): return tell('분석이 끝난 후 연결하세요.')
    if codex_cli.connected():
        ai.update(mode='codex')
        return tell('이미 로그인되어 있습니다. Codex 모드로 설정했습니다.')
    if not choose('공식 Codex CLI를 앱 전용 폴더에 설치하고 브라우저에서 ChatGPT 로그인을 진행합니다. 분석에 구독 사용량이 소모됩니다.', ['설치 및 로그인 계속']):
        return
    ai.update(mode='codex')
    try:
        ok=codex_cli.login()
    except Exception:
        return tell('Codex 설치 또는 로그인 실패 · 네트워크와 저장 공간을 확인한 뒤 다시 시도하세요.')
    tell('ChatGPT 연결 완료 · Codex 모드' if ok else '로그인이 완료되지 않았습니다. 다시 시도하세요.')


def select_mode():
    labels=['Codex CLI · ChatGPT','정량 전용','OpenAI API · 별도 과금']
    selected=choose('다음 분석부터 적용합니다. 다른 방식으로 자동 전환하지 않습니다.',labels)
    if selected:
        mode=['codex','off','api'][labels.index(selected)]
        if mode=='api' and not creds.openai_key():
            register()
            if not creds.openai_key(): return
        ai.update(mode=mode)


def register():
    key=ask('OpenAI API 키를 입력하세요. 분석 시 종목 코드·이름이 전송되며 API 및 웹 검색 요금이 발생할 수 있습니다.')
    if not key: return
    if not key.startswith('sk-') or not key.isascii() or any(c.isspace() for c in key):
        return tell('API 키 형식을 확인하세요.')
    creds._kr().set_password('ICARUS-OpenAI','api_key',key)
    tell('키체인에 저장했습니다. 실제 연결은 다음 분석 때 확인합니다.')


def toss():
    ident=ask('토스증권 Open API Client ID')
    if not ident: return
    secret=ask('토스증권 Open API Client Secret')
    if not secret: return
    k=creds._kr()
    creds.unlink()
    k.set_password(creds.SERVICE,'client_id',ident)
    k.set_password(creds.SERVICE,'client_secret',secret)
    tell('토스 키를 저장했습니다. 보유 조회와 수동 주문은 계좌 연결 후 사용할 수 있습니다.')


def account():
    import broker
    if not creds.saved(): return tell('먼저 토스 키를 등록하세요.')
    ids=broker.accounts(creds.auth().key)
    if not ids: return tell('계좌가 없습니다.')
    labels=[f'{i+1} · 계좌 끝자리 {v[-4:]}' for i,v in enumerate(ids)]
    label=choose('보유 조회 및 수동 실주문에 사용할 계좌',labels)
    if label: creds._kr().set_password(creds.SERVICE,'account',ids[labels.index(label)])


def manual_window():
    import manual,threading,webbrowser
    f=DATA/'matrix/dashboard.html'
    page=f.read_text() if f.exists() else '<p>일일 판단 후 결과가 표시됩니다.</p>'
    srv,url=manual.server(manual.connect(),page)
    with srv:
        thread=threading.Thread(target=srv.serve_forever,daemon=True)
        thread.start()
        try:
            webbrowser.open(url)
            script('''with timeout of 3600 seconds
display dialog "수동 실주문 창이 열려 있습니다. 사용 후 아래 버튼으로 서버를 종료하세요. 최대 1시간 후 종료됩니다." with title "ICARUS" buttons {"서버 종료"}
end timeout''')
        finally:
            srv.shutdown()
            thread.join()


def migrate():
    if running(): return tell('현재 분석이 끝난 뒤 가져오세요.')
    choice=script('return POSIX path of (choose folder with prompt "기존 ICARUS의 daily 폴더를 선택하세요")')
    if not choice: return
    src=Path(choice)
    if src.resolve()==DATA.resolve() or not any((src/n/'bars.json').is_file() for n in ('US','KR')):
        return tell('기존 daily 폴더에서 시세 파일을 찾을 수 없습니다.')
    names=('US','KR','matrix','sec_contact.txt')
    if any((DATA/n).exists() for n in names): return tell('기존 파일 보호를 위해 덮어쓰지 않습니다.')
    for name in names:
        path=src/name
        if path.is_symlink(): continue
        if path.is_dir():
            shutil.copytree(path,DATA/name,ignore=lambda root,files:[s for s in files if (Path(root)/s).is_symlink()])
        elif path.is_file(): shutil.copy2(path,DATA/name)
    tell('복사했습니다. 저장 자료 분석으로 결과를 갱신하세요.')


def open_file(p):
    if p.exists(): subprocess.run(['/usr/bin/open',str(p)],check=True)
    else: tell('아직 결과가 없습니다. 먼저 분석을 실행하세요.')


def old_schedule():
    if not PLIST.exists(): return False
    try:
        return str(BASE/'daily.py') not in plistlib.loads(PLIST.read_bytes())['ProgramArguments']
    except Exception:
        return True


def check_schedule():
    if not old_schedule(): return
    action=choose('이전 버전 예약이 남아 있어 유료 API를 호출할 수 있습니다. 닫으면 기존 예약이 유지됩니다.', ['이전 예약 해제','2.9.1로 예약 교체'])
    if not action: return
    if action=='2.9.1로 예약 교체' and not creds.saved():
        return tell('토스 키를 먼저 등록하세요. 기존 예약은 유지됩니다.')
    creds.schedule(action=='2.9.1로 예약 교체')


def menu():
    DATA.mkdir(exist_ok=True)
    try: check_schedule()
    except (Exception,SystemExit): tell('기존 예약을 확인하세요. 예약 변경이 완료되지 않았습니다.')
    options=['결과 열기','오늘 분석 시작','저장 자료 분석','진행 기록 열기','Codex 설치 · ChatGPT 로그인','AI 분석 횟수 제한','토스 키 등록','계좌 연결','SEC 연락 이메일','기존 daily 가져오기','평일 22:40 예약 등록','예약 해제','수동 실주문 열기','계좌 연결 해제','OpenAI 키 삭제','토스 키 삭제','AI 방식 선택','Codex 로그아웃','OpenAI API 키 등록']
    while True:
        try:
            msg='분석 중' if running() else '대기'
            mode=ai.settings()['mode']
            msg+='  ·  '+(('Codex 연결됨' if codex_cli.connected() else 'Codex 로그인 필요') if mode=='codex' else ('유료 API' if mode=='api' else '정량 전용'))
            msg+='  ·  토스 '+('키 등록됨' if creds.saved() else '키 없음')
            msg+='  ·  '+('이전 버전 예약 주의' if old_schedule() else '예약 파일 있음' if PLIST.exists() else '예약 없음')
            value=choose(msg,[options[4],options[1],options[0],options[16]]+[v for j,v in enumerate(options) if j not in (4,1,0,16)])
            if not value: break
            i=options.index(value)
            if i==0: open_file(DATA/'matrix/dashboard.html')
            elif i==1: launch(['--auto'])
            elif i==2: launch(['--analyze'])
            elif i==3: open_file(LOG)
            elif i==4: connect_codex()
            elif i==5:
                v=ask('분석 1회당 AI 묶음 수 0~30 (기본 12, 0은 정량 전용). 한 묶음은 최대 6종목이며 검색 횟수와 소모량은 달라집니다.',False)
                if v.isdigit() and int(v)<=30:
                    ai.update(batches=int(v))
                    tell(f'다음 분석부터 최대 {int(v)}회')
                elif v: tell('0~30 사이 정수를 입력하세요.')
            elif i==6: toss()
            elif i==7: account()
            elif i==8:
                mail=ask('SEC 공시 요청에 사용할 이메일',False)
                if mail.isascii() and '@' in mail and ' ' not in mail: (DATA/'sec_contact.txt').write_text(mail)
            elif i==9: migrate()
            elif i in (10,11):
                creds.schedule(i==10)
                tell('평일 22:40 맥 현지 시각으로 등록했습니다.' if i==10 else '예약을 해제했습니다.')
            elif i==12: manual_window()
            elif i==13: creds.unlink()
            elif i==14: creds._kr().delete_password('ICARUS-OpenAI','api_key')
            elif i==15:
                creds.schedule(False)
                creds.unlink()
                creds.forget()
            elif i==16: select_mode()
            elif i==17:
                if running(): tell('분석이 끝난 후 로그아웃하세요.')
                elif codex_cli.BIN.exists():
                    code=codex_cli.auth('logout').returncode
                    tell('ICARUS 전용 Codex 로그아웃 완료' if not code else '로그아웃 상태를 확인하세요.')
            elif i==18: register()
        except (Exception,SystemExit) as error:
            tell('작업 실패 · '+type(error).__name__+' · 키체인 접근 권한, 토스 키와 허용 IP를 확인하세요.')


if __name__=='__main__':
    os.umask(0o077)
    menu()

"""JUPITER 0.5 • local command router for macOS."""
import os, re, shutil, sqlite3, subprocess, sys, tempfile
from pathlib import Path
from contextlib import closing
from urllib.parse import quote_plus

HOME = Path.home() / "Library/Application Support/JUPITER"
APPS = {"사파리":"Safari","크롬":"Google Chrome","메모":"Notes","계산기":"Calculator",
        "파인더":"Finder","캘린더":"Calendar","터미널":"Terminal","코드":"Visual Studio Code"}
WEB = {"유튜브":"https://www.youtube.com/", "구글":"https://www.google.com/",
       "깃허브":"https://github.com/", "챗지피티":"https://chatgpt.com/"}
HELP = """주피터, 유튜브 열어
사파리 열어  ·  볼륨 30  ·  검색 경북대
파일 찾기 보고서  ·  시간
기억 연구 주제는 길이 일반화
기억 목록  ·  회상 연구  ·  잊기 1
AI 다음 실험을 설계해줘

AI 접두어를 붙인 질문만 Codex로 전송해요.
기억은 현재 맥에만 저장해요."""
def run(args, timeout=12, **kw):
    return subprocess.run(args, stdin=subprocess.DEVNULL, capture_output=True, text=True,
                          check=True, timeout=timeout, **kw).stdout.strip()

def memory(op, value=''):
    HOME.mkdir(mode=0o700, parents=True, exist_ok=True)
    with closing(sqlite3.connect(HOME/'memory.sqlite3')) as db, db:
        db.execute('CREATE TABLE IF NOT EXISTS notes(id INTEGER PRIMARY KEY AUTOINCREMENT, body TEXT)')
        if op=='기억':
            key=db.execute('INSERT INTO notes(body) VALUES (?)',(value,)).lastrowid
            return f'기억 #{key} 저장 완료'
        if op=='잊기':
            deleted=db.execute('DELETE FROM notes WHERE id=?',(value,)).rowcount
            return '삭제 완료' if deleted else '해당 번호가 없어.'
        rows=db.execute('SELECT id,body FROM notes WHERE instr(body,?)>0 ORDER BY id DESC LIMIT 20',(value,))
        return '\n'.join(f'#{k}  {v}' for k,v in rows) or '일치하는 기억이 없어.'

def ask(question):
    exe=shutil.which('codex')
    if not exe:
        return 'Codex CLI가 필요해. README.md의 연결 방법을 확인해줘.'
    with tempfile.TemporaryDirectory() as folder:
        path=Path(folder)/'answer.txt'
        run([exe,'exec','--skip-git-repo-check','--sandbox','read-only',
             '-m','gpt-6.3-astra','-o',str(path),'--',
             '너는 JUPITER야. 도구 없이 다음 질문에 한국어로 답해줘.\n'+question],
            timeout=180,cwd=folder)
        return path.read_text().strip()

def command(raw):
    s=re.sub(r'^(?:주피터|jupiter)(?:[,，! ]+|$)','',raw.strip(),flags=re.I).strip()
    if s in ('','도움말','?'): return HELP
    if s=='시간':
        from datetime import datetime
        return datetime.now().strftime('%Y-%m-%d  %H:%M')
    if s=='기억 목록': return memory('회상')
    if m:=re.fullmatch(r'(기억|회상)\s+(.+)',s): return memory(*m.groups())
    if m:=re.fullmatch(r'잊기 (\d{1,12})',s): return memory('잊기',m[1])
    if m:=re.fullmatch(r'AI\s+(.+)',s,re.I): return ask(m[1])
    if m:=re.fullmatch(r'볼륨 (\d{1,3})%?',s):
        n=int(m[1])
        if n>100: return '볼륨은 0부터 100까지 지정해줘.'
        run(['/usr/bin/osascript','-e',f'set volume output volume {n}'])
        return f'볼륨 {n}% 요청 완료'
    if m:=re.fullmatch(r'파일 찾기 (.+)',s):
        names=run(['/usr/bin/mdfind','-onlyin',str(Path.home()),'-name',m[1]])
        return '\n'.join(names.splitlines()[:10]) or 'Spotlight 검색 결과가 없어.'
    if s.startswith('검색 '):
        args=['https://www.google.com/search?q='+quote_plus(s[3:].strip())]
    else:
        target=re.sub(r'\s*(열어줘|열어|실행|켜줘|켜)$','',s).strip()
        if target in WEB: args=[WEB[target]]
        elif target in APPS: args=['-a',APPS[target]]
        else: return '모르는 명령이야. 도움말을 입력해줘.'
    run(['/usr/bin/open',*args])
    return '열기 요청 완료'

def execute(s):
    try: return command(s)
    except subprocess.TimeoutExpired: return '응답 시간이 초과됐어.'
    except subprocess.CalledProcessError as e: return '실행 실패\n'+e.stderr[-600:]
    except (OSError,sqlite3.Error) as e: return str(e)

if __name__=='__main__':
    os.umask(0o077)
    if len(sys.argv)>1: print(execute(' '.join(sys.argv[1:])))
    else:
        print(HELP)
        while True:
            try: line=input('♃  ')
            except (KeyboardInterrupt,EOFError): break
            if line.strip() in ('종료','exit'): break
            print(execute(line))

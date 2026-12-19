"""Isolated ChatGPT login and read-only Codex research. No access to brokerage credentials."""
import base64
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import tarfile
import tempfile
from urllib.parse import urlsplit
from urllib.request import urlopen

ROOT=Path(__file__).resolve().parent
HOME=ROOT/'codex-home'
VERSION='0.179.0'
BIN=ROOT/'tools'/VERSION/'codex'
DIST={
    'arm64':('arm64','aarch64','JOzMa/uSwC1HH4qnyNtWF9Mr5cwjF1ZEyC+JlahIja13aBw8K1rEKdSJhYSUddG2aprUwlaIPHAtjs8QSQjnMg=='),
    'x86_64':('x64','x86_64','k0UcN5+YNcOD7MsRSP8mhhKRid82/rRrsIRgEmxRv2rm6pek7rOQVFe7uwWyCLpQPQt+H2xpKC+u1oYSHaNSkQ==')
}


def install():
    if BIN.is_file(): return
    arch,target,digest=DIST[platform.machine()]
    url=f'https://registry.npmjs.org/@openai/codex/-/codex-{VERSION}-darwin-{arch}.tgz'
    BIN.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=BIN.parent) as tmp:
        archive=Path(tmp)/'codex.tgz'
        sha=hashlib.sha512()
        with urlopen(url,timeout=120) as src,archive.open('wb') as out:
            while chunk:=src.read(1024*1024):
                sha.update(chunk)
                out.write(chunk)
        if sha.digest()!=base64.b64decode(digest):
            raise ValueError('Codex package integrity')
        with tarfile.open(archive,'r:gz') as tar:
            info=tar.getmember(f'package/vendor/{target}-apple-darwin/bin/codex')
            if not info.isfile(): raise ValueError('Codex package layout')
            stage=Path(tmp)/'codex'
            with tar.extractfile(info) as src,stage.open('wb') as out:
                shutil.copyfileobj(src,out)
            stage.chmod(0o700)
            stage.replace(BIN)


def environment():
    HOME.mkdir(exist_ok=True,mode=0o700)
    env={k:os.environ[k] for k in ('HOME','USER','LOGNAME','LANG','TMPDIR','__CF_USER_TEXT_ENCODING') if k in os.environ}
    env.update(CODEX_HOME=str(HOME),PATH='/usr/bin:/bin:/usr/sbin:/sbin',NO_COLOR='1')
    return env


def auth(*args):
    with tempfile.TemporaryDirectory() as wd:
        return subprocess.run([str(BIN),'-c','forced_login_method="chatgpt"',*args],
            env=environment(),cwd=wd,stdin=subprocess.DEVNULL,capture_output=True,
            timeout=300 if args==('login',) else 12,text=True,errors='replace')


def connected():
    if not BIN.is_file(): return False
    try:
        p=auth('login','status')
        msg=(p.stdout+' '+p.stderr).lower()
        return p.returncode==0 and 'chatgpt' in msg and not re.search(r'api[ _-]?key',msg)
    except (OSError,subprocess.SubprocessError):
        return False


def login():
    install()
    if not connected(): auth('login')
    return connected()


def parse_events(stdout,session):
    urls=set()
    complete=False
    for line in stdout.splitlines():
        evt=json.loads(line)
        kind=evt.get('type')
        if kind=='turn.completed':
            complete=True
            usage=evt.get('usage') or {}
            session.inputs+=usage.get('input_tokens',0)
            session.outputs+=usage.get('output_tokens',0)
        if kind=='turn.failed': raise ValueError('failed')
        if kind!='item.completed': continue
        item=evt.get('item') or {}
        if item.get('type') in ('command_execution','mcp_tool_call','file_change'):
            raise ValueError('unexpected tool')
        if item.get('type') not in ('web_search','webSearch'): continue
        if item.get('status') in ('failed','error'): continue
        session.searches+=1
        action=item.get('action') or {}
        sources=(item.get('results') or [])+(action.get('sources') or [])
        if action.get('type') in ('open_page','openPage','find_in_page','findInPage'):
            sources.append(action)
        for src in sources:
            url=src.get('url') if isinstance(src,dict) else None
            if not isinstance(url,str) or not url.startswith('https://'): continue
            info=urlsplit(url)
            if info.hostname and not info.username and not info.password: urls.add(url)
    if not complete: raise ValueError('incomplete')
    return urls


def execute(prompt,schema,session):
    with tempfile.TemporaryDirectory() as tmp:
        folder=Path(tmp)
        shape=folder/'schema.json'
        output=folder/'answer.json'
        shape.write_text(json.dumps(schema))
        args=[str(BIN),'--search','exec','--ignore-user-config','--ephemeral',
              '--skip-git-repo-check','--sandbox','read-only','--json',
              '--disable','shell_tool','--disable','apps','--disable','plugins',
              '-c','forced_login_method="chatgpt"','--output-schema',str(shape),
              '--output-last-message',str(output),'-']
        instructions=('웹 검색 도구만 사용하라. 로컬 파일을 읽거나 명령을 실행하지 마라. '
                      '인용할 원문은 반드시 검색 도구로 직접 열고, 확인한 HTTPS URL을 정확히 기록하라. '
                      '열지 못한 출처는 빼고 근거가 없으면 stance=0, links=[]로 반환하라.\n')
        p=subprocess.run(args,input=instructions+prompt,cwd=folder,env=environment(),
                         capture_output=True,text=True,encoding='utf8',timeout=300)
        if p.returncode:
            raise RuntimeError('Codex unavailable')
        found=parse_events(p.stdout,session)
        result=json.loads(output.read_text())
        if not isinstance(result,dict) or not isinstance(result.get('items'),list):
            raise ValueError('invalid schema')
        return result,found

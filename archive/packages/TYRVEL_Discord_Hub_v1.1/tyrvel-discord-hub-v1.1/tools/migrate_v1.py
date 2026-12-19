"""Safely copy v1.0 runtime config and snapshot SQLite DB into v1.1.

Stop v1.0 first. This script does not change or delete the v1.0 project.
"""
from __future__ import annotations

import argparse
from pathlib import Path
import re
import shutil
import sqlite3


def db_path_in_env(env_text: str) -> str:
    for line in env_text.splitlines():
        m = re.match(r'^\s*(?:export\s+)?DATABASE_PATH\s*=\s*(.*?)\s*$', line)
        if m:
            value = m.group(1).split(' #', 1)[0].strip().strip('"\'')
            return value or 'data/tyrvel.sqlite3'
    return 'data/tyrvel.sqlite3'


def main() -> None:
    parser = argparse.ArgumentParser(description='Copy v1.0 config and SQLite snapshot to v1.1 (never overwrites)')
    parser.add_argument('old_project', type=Path)
    args = parser.parse_args()
    old = args.old_project.expanduser().resolve()
    new = Path(__file__).resolve().parents[1]
    src_env = old / '.env'
    dst_env = new / '.env'
    if not src_env.is_file():
        parser.error(f'이전 .env 파일을 찾을 수 없습니다: {src_env}')
    if dst_env.exists():
        parser.error(f'새 .env가 이미 존재합니다: {dst_env} (덮어쓰지 않음)')
    env_content = src_env.read_text(encoding='utf-8')
    db_raw = db_path_in_env(env_content)
    old_db = Path(db_raw).expanduser()
    if not old_db.is_absolute():
        old_db = old / old_db
    old_db = old_db.resolve()

    # Always create an isolated copy inside v1.1, preserving the v1.0 database.
    new_rel = Path('data/tyrvel.sqlite3')
    new_db = new / new_rel
    if new_db.exists():
        parser.error(f'새 DB가 이미 존재합니다: {new_db} (덮어쓰지 않음)')
    if old_db.is_file():
        new_db.parent.mkdir(parents=True, exist_ok=True)
        try:
            with sqlite3.connect(f'file:{old_db.as_posix()}?mode=ro', uri=True, timeout=20) as source:
                with sqlite3.connect(new_db, timeout=20) as destination:
                    source.backup(destination)
                    if destination.execute('PRAGMA quick_check').fetchone()[0] != 'ok':
                        raise RuntimeError('백업 무결성 검사 실패')
        except Exception:
            new_db.unlink(missing_ok=True)
            raise
    else:
        print('이전 DB가 없어 신규 DB로 시작합니다. 데이터가 이미 있다면 작업을 중단하고 경로를 확인하세요.')

    lines = env_content.splitlines()
    replacements = 0
    for i, line in enumerate(lines):
        if re.match(r'^\s*(?:export\s+)?DATABASE_PATH\s*=', line):
            lines[i] = 'DATABASE_PATH=data/tyrvel.sqlite3'
            replacements += 1
    if not replacements:
        lines.append('DATABASE_PATH=data/tyrvel.sqlite3')
    dst_env.write_text('\n'.join(lines) + '\n', encoding='utf-8')
    dst_env.chmod(0o600)
    print('✅ v1.1 준비 완료: .env 복사 및 데이터베이스 스냅샷 생성')
    print('원본 v1.0 프로젝트는 변경하지 않았습니다. 두 봇을 동시에 실행하지 마세요.')


if __name__ == '__main__':
    main()

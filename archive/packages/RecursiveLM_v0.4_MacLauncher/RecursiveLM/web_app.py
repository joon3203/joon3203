"""RecursiveLM local-only web dashboard. No Flask or extra web dependencies.

Run: python web_app.py --open
Browser API starts non-blocking jobs; weights live entirely on localhost.
"""
from __future__ import annotations

import argparse
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import threading
import time
from urllib.parse import urlparse
import webbrowser

ROOT = Path(__file__).resolve().parent
STATIC = ROOT / 'web'
ADAPTER = ROOT / 'adapters' / 'qwen_rsi'
REPORT = ROOT / 'reports' / 'pretrained_rsi.json'


def utc_now():
    return datetime.now().astimezone().isoformat(timespec='seconds')


def clipped_int(obj, key, default, low, high):
    try:
        val = int(obj.get(key, default))
    except (ValueError, TypeError):
        raise ValueError(f'{key}: 숫자를 입력해주세요.')
    if val < low or val > high:
        raise ValueError(f'{key}: {low}~{high} 범위만 허용됩니다.')
    return val


class JobManager:
    def __init__(self):
        self.lock = threading.Lock()
        self.active = None
        self.last = None
        self.counter = 0
        self.cache = None
        self.device = '자동 (Apple Silicon MPS 지원)'
        self.cancel = threading.Event()

    def snapshot(self):
        with self.lock:
            result = {'active': self._copy(self.active), 'last': self._copy(self.last),
                      'loaded': self.cache is not None, 'device': self.device,
                      'base': 'Qwen2.5-0.5B-Instruct', 'adapter': str(ADAPTER.relative_to(ROOT)),
                      'server_time': utc_now()}
        return result

    @staticmethod
    def _copy(job):
        if job is None:
            return None
        return json.loads(json.dumps(job, ensure_ascii=False))

    def record(self, job_id, message):
        with self.lock:
            if self.active is not None and self.active['id'] == job_id:
                self.active['logs'].append({'time': utc_now(), 'message': str(message)[:2000]})
                self.active['logs'] = self.active['logs'][-130:]

    def begin(self, task, payload):
        if task not in ('chat', 'improve', 'eval'):
            raise ValueError('지원하지 않는 작업입니다.')
        with self.lock:
            if self.active is not None:
                raise RuntimeError('진행 중인 작업이 있습니다. 완료 후 다시 시도하세요.')
            self.counter += 1
            job = {'id': self.counter, 'type': task, 'status': 'running',
                   'started': utc_now(), 'finished': None, 'stage': '작업 준비 중',
                   'logs': [], 'result': None, 'error': None}
            self.active = job
            self.cancel.clear()
        worker = threading.Thread(target=self._execute, args=(job['id'], task, payload),
                                  daemon=True, name=f'rsi-{task}-{job["id"]}')
        worker.start()
        return job['id']

    def update_stage(self, job_id, stage):
        with self.lock:
            if self.active and self.active['id'] == job_id:
                self.active['stage'] = stage

    def _model(self, job_id):
        if self.cache is not None:
            return self.cache
        self.update_stage(job_id, '모델 불러오는 중 (최초 실행 시 다운로드)')
        self.record(job_id, 'Qwen2.5-0.5B-Instruct 모델 불러오는 중. 첫 실행에만 네트워크가 필요합니다.')
        import pretrained_rsi as lm
        from rsi_lm import choose_device
        device = choose_device('auto')
        components = lm.get_components(lm.BASE, str(ADAPTER), device)
        self.cache = components
        self.device = str(device)
        self.record(job_id, f'모델 로드 완료 ({device})')
        return components

    def _execute(self, job_id, task, payload):
        try:
            import pretrained_rsi as lm
            tok, model = self._model(job_id)
            if task == 'chat':
                self.update_stage(job_id, 'AI가 답변 생성 중')
                self.record(job_id, '응답을 생성하는 중...')
                result = {'answer': lm.respond(tok, model, payload['messages'],
                                               max_new_tokens=payload['max_tokens'])}
            elif task == 'eval':
                self.update_stage(job_id, '독립 검증 문제 평가 중')
                count = payload['eval_count']
                result = {which: lm.evaluate(tok, model, which, count)
                          for which in ('val', 'test')}
            else:
                self.update_stage(job_id, '자기개선 수행 중')
                params = argparse.Namespace(
                    command='improve', device='auto', base=lm.BASE,
                    adapter=str(ADAPTER), report=str(REPORT),
                    rounds=payload['rounds'], proposals=payload['proposals'],
                    steps=payload['steps'], batch_size=payload['batch_size'],
                    eval_count=payload['eval_count'], temperature=0.9,
                    lr=0.0002, seed=41,
                    oracle_correction=payload['oracle_correction'],
                    prompt='', max_tokens=128)
                result = lm.run(params, components=(tok, model),
                                on_event=lambda line: self.record(job_id, line),
                                should_stop=self.cancel.is_set)
            with self.lock:
                if self.active and self.active['id'] == job_id:
                    self.active['status'] = 'done'
                    self.active['result'] = result
                    self.active['stage'] = '완료'
        except Exception as exc:
            with self.lock:
                if self.active and self.active['id'] == job_id:
                    self.active['status'] = 'error'
                    self.active['error'] = f'{type(exc).__name__}: {exc}'
                    self.active['stage'] = '실패'
                    self.active['logs'].append({'time': utc_now(), 'message': self.active['error']})
        finally:
            with self.lock:
                if self.active and self.active['id'] == job_id:
                    self.active['finished'] = utc_now()
                    self.last = self.active
                    self.active = None

    def stop(self):
        with self.lock:
            if not self.active or self.active['type'] != 'improve':
                raise ValueError('중단 가능한 개선 작업이 없습니다.')
            self.cancel.set()
        return '현재 라운드가 끝난 뒤 중단합니다.'


MANAGER = JobManager()


class Handler(BaseHTTPRequestHandler):
    server_version = 'RecursiveLM/0.3'
    protocol_version = 'HTTP/1.1'

    def log_message(self, fmt, *args):
        # Default access logs would spam the Terminal every second during polling.
        if not self.path.startswith('/api/status'):
            super().log_message(fmt, *args)

    def send_bytes(self, payload: bytes, content_type, status=200):
        self.send_response(status)
        self.send_header('Content-Type', content_type)
        self.send_header('Content-Length', str(len(payload)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('X-Frame-Options', 'DENY')
        self.send_header('Content-Security-Policy',
                         "default-src 'self'; img-src 'self' data:; style-src 'self'; "
                         "script-src 'self'; connect-src 'self'; font-src 'self'; "
                         "object-src 'none'; frame-ancestors 'none'; base-uri 'none'")
        self.end_headers()
        self.wfile.write(payload)

    def send_json(self, obj, status=200):
        self.send_bytes(json.dumps(obj, ensure_ascii=False).encode(),
                        'application/json; charset=utf-8', status)

    def do_GET(self):
        path = urlparse(self.path).path
        if path == '/api/status':
            return self.send_json(MANAGER.snapshot())
        if path == '/api/history':
            history_file = ADAPTER / 'history.json'
            report = None
            if REPORT.exists():
                try:
                    report = json.loads(REPORT.read_text(encoding='utf-8'))
                except (json.JSONDecodeError, OSError):
                    pass
            history = []
            if history_file.exists():
                try:
                    history = json.loads(history_file.read_text(encoding='utf-8'))
                except (json.JSONDecodeError, OSError):
                    pass
            return self.send_json({'history': history[-100:], 'report': report})
        if path == '/api/health':
            return self.send_json({'ok': True})
        files = {'/': ('index.html', 'text/html; charset=utf-8'),
                 '/styles.css': ('styles.css', 'text/css; charset=utf-8'),
                 '/app.js': ('app.js', 'text/javascript; charset=utf-8')}
        if path not in files:
            return self.send_json({'error': '경로를 찾을 수 없습니다.'}, 404)
        name, content_type = files[path]
        return self.send_bytes((STATIC / name).read_bytes(), content_type)

    def do_POST(self):
        origin = self.headers.get('Origin', '')
        host = self.headers.get('Host', '')
        # Bind to loopback and reject Host mismatches / localhost DNS rebinding.
        if host not in (f'127.0.0.1:{self.server.server_port}', f'localhost:{self.server.server_port}'):
            return self.send_json({'error': '로컬 호스트에서만 요청할 수 있습니다.'}, 403)
        # Accept only same-origin requests to limit cross-site localhost CSRF.
        if origin and origin not in (f'http://{host}', f'https://{host}'):
            return self.send_json({'error': '요청 출처가 다릅니다.'}, 403)
        if self.headers.get('Content-Type', '').split(';')[0] != 'application/json':
            return self.send_json({'error': 'JSON만 허용됩니다.'}, 415)
        try:
            length = int(self.headers.get('Content-Length', '0'))
            if length < 0 or length > 16_384:
                raise ValueError('요청이 너무 큽니다.')
            data = json.loads(self.rfile.read(length))
            if not isinstance(data, dict):
                raise ValueError('JSON 객체가 필요합니다.')
            path = urlparse(self.path).path
            if path == '/api/chat':
                messages = data.get('messages', [])
                if (not isinstance(messages, list) or not messages or len(messages) > 17):
                    raise ValueError('대화는 최근 17개 메시지만 전달할 수 있습니다.')
                for msg in messages:
                    if (not isinstance(msg, dict) or msg.get('role') not in ('user', 'assistant')
                        or not isinstance(msg.get('content'), str)
                        or len(msg['content']) > 2500):
                        raise ValueError('유효하지 않은 대화 내용입니다.')
                if messages[-1]['role'] != 'user':
                    raise ValueError('마지막 메시지는 사용자 메시지여야 합니다.')
                params = {'messages': messages,
                          'max_tokens': clipped_int(data, 'max_tokens', 160, 16, 320)}
                job_id = MANAGER.begin('chat', params)
            elif path == '/api/improve':
                params = {
                    'rounds': clipped_int(data, 'rounds', 1, 1, 10),
                    'proposals': clipped_int(data, 'proposals', 8, 1, 100),
                    'steps': clipped_int(data, 'steps', 4, 1, 100),
                    'batch_size': clipped_int(data, 'batch_size', 2, 1, 8),
                    'eval_count': clipped_int(data, 'eval_count', 12, 4, 100),
                    'oracle_correction': data.get('oracle_correction', False) is True,
                }
                job_id = MANAGER.begin('improve', params)
            elif path == '/api/eval':
                params = {'eval_count': clipped_int(data, 'eval_count', 12, 4, 100)}
                job_id = MANAGER.begin('eval', params)
            elif path == '/api/cancel':
                return self.send_json({'message': MANAGER.stop()})
            else:
                return self.send_json({'error': '알 수 없는 작업입니다.'}, 404)
            return self.send_json({'job_id': job_id, 'status': 'queued'}, 202)
        except (ValueError, json.JSONDecodeError) as exc:
            return self.send_json({'error': str(exc)}, 400)
        except RuntimeError as exc:
            return self.send_json({'error': str(exc)}, 409)


def main():
    parser = argparse.ArgumentParser(description='RecursiveLM web dashboard')
    parser.add_argument('--port', type=int, default=8766)
    parser.add_argument('--open', action='store_true')
    args = parser.parse_args()
    url = f'http://127.0.0.1:{args.port}'
    server = ThreadingHTTPServer(('127.0.0.1', args.port), Handler)
    print('\n'+'='*58+'\n  RECURSIVE LM — LOCAL RESEARCH CONSOLE\n'
          +f'  {url}\n  종료: 터미널 창에서 Control+C\n'+'='*58, flush=True)
    if args.open:
        threading.Thread(target=lambda: (time.sleep(0.8), webbrowser.open(url)),
                         daemon=True).start()
    try:
        server.serve_forever(poll_interval=0.2)
    except KeyboardInterrupt:
        print('서버 종료')
    finally:
        server.server_close()


if __name__ == '__main__':
    main()

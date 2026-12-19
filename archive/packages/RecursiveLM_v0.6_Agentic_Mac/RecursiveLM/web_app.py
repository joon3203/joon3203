"""RecursiveLM local-only web dashboard. No Flask or extra web dependencies.

Run: python web_app.py --open
Browser API starts non-blocking jobs; weights live entirely on localhost.
"""
from __future__ import annotations

import argparse
import agent_core
import gc
from datetime import datetime, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import threading
import time
from urllib.parse import urlparse, parse_qs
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
        self.chat_cache = None
        self.chat_model_id = None
        self.research_cache = None
        self.chosen_chat_model = '1.5b'
        self.device = '자동 (Apple Silicon MPS 지원)'
        self.cancel = threading.Event()

    def snapshot(self):
        with self.lock:
            result = {'active': self._copy(self.active), 'last': self._copy(self.last),
                      'loaded': self.chat_cache is not None or self.research_cache is not None,
                      'chat_loaded': self.chat_cache is not None,
                      'research_loaded': self.research_cache is not None,
                      'chat_model': self.chosen_chat_model,
                      'device': self.device,
                      'base': 'Qwen2.5-0.5B-Instruct (RSI)',
                      'adapter': str(ADAPTER.relative_to(ROOT)),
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
        if task not in ('chat', 'improve', 'eval', 'agent', 'tune'):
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

    @staticmethod
    def _release_cache():
        gc.collect()
        try:
            import torch
            if hasattr(torch, 'mps') and torch.backends.mps.is_available():
                torch.mps.empty_cache()
        except Exception:
            pass

    def _chat_model(self, job_id, model_key):
        import pretrained_rsi as lm
        from rsi_lm import choose_device
        if model_key not in lm.CHAT_MODELS:
            raise ValueError('지원되지 않는 채팅 모델입니다.')
        if self.chat_cache is not None and self.chat_model_id == model_key:
            return self.chat_cache
        self.chat_cache = None
        self.chat_model_id = None
        self.research_cache = None
        self._release_cache()
        base_id = lm.CHAT_MODELS[model_key]
        self.update_stage(job_id, '대화 모델 로딩 중 (최초 선택 시 다운로드)')
        self.record(job_id, f'{base_id} 모델을 로드합니다. 이 모델은 학습하지 않습니다.')
        device = choose_device('auto')
        result = lm.get_chat_components(base_id, device)
        self.chat_cache = result
        self.chat_model_id = model_key
        self.device = str(device)
        self.record(job_id, f'대화 모델 준비 완료 ({device})')
        return result

    def _research_model(self, job_id):
        if self.research_cache is not None:
            return self.research_cache
        self.chat_cache = None
        self.chat_model_id = None
        self._release_cache()
        self.update_stage(job_id, '실험용 0.5B 모델 로딩 중')
        self.record(job_id, '기존 0.5B 모델의 RSI 실험용 LoRA를 로드합니다.')
        import pretrained_rsi as lm
        from rsi_lm import choose_device
        device = choose_device('auto')
        self.research_cache = lm.get_components(lm.BASE, str(ADAPTER), device)
        self.device = str(device)
        return self.research_cache

    def _execute(self, job_id, task, payload):
        try:
            import pretrained_rsi as lm
            if task == 'chat':
                tok, model = self._chat_model(job_id, payload['model'])
                self.update_stage(job_id, 'AI가 답변 생성 중')
                self.record(job_id, '응답을 생성하는 중...')
                answer = lm.respond(tok, model, lm.chat_messages(payload['messages']),
                                    max_new_tokens=payload['max_tokens'], temperature=0.45)
                result = {'answer': answer, 'model': payload['model']}
            elif task in ('agent', 'tune'):
                tok, model = self._chat_model(job_id, payload['model'])
                self.update_stage(job_id, '자율 에이전트 작업 중' if task == 'agent' else '에이전트 전략 평가 중')
                llm = lambda history, max_tokens, temperature: lm.respond(
                    tok, model, history, max_new_tokens=max_tokens, temperature=temperature)
                if task == 'agent':
                    result = agent_core.run_goal(
                        payload['goal'], llm,
                        emit=lambda msg: self.record(job_id, msg), stop=self.cancel.is_set,
                        max_steps=payload['steps'], context=payload.get('context', ''))
                else:
                    result = agent_core.tune_strategy(
                        llm, emit=lambda msg: self.record(job_id, msg), stop=self.cancel.is_set)
            else:
                tok, model = self._research_model(job_id)
                if task == 'eval':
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
            if not self.active or self.active['type'] not in ('improve', 'agent', 'tune'):
                raise ValueError('중단 가능한 개선 작업이 없습니다.')
            self.cancel.set()
        return '현재 모델 호출 또는 학습 라운드가 끝나면 중단합니다.'


MANAGER = JobManager()


class Autopilot:
    """Best-effort local recurring goal execution, only while server is running."""
    FILE = agent_core.STATE / 'autopilot.json'

    def __init__(self, manager):
        self.manager = manager
        self.lock = threading.RLock()
        self.config = {'enabled': False, 'goal': '', 'model': '3b', 'steps': 8,
                       'interval_minutes': 30, 'max_daily': 3, 'auto_tune': False,
                       'day': '', 'today_count': 0, 'last_run': None,
                       'previous_summary': '', 'last_result_id': None}
        if self.FILE.exists():
            try:
                restored = json.loads(self.FILE.read_text(encoding='utf-8'))
                self.config.update({k:v for k,v in restored.items() if k in self.config})
            except (ValueError, OSError):
                pass

    def _save(self):
        self.FILE.parent.mkdir(exist_ok=True, parents=True)
        self.FILE.write_text(json.dumps(self.config, ensure_ascii=False, indent=2), encoding='utf-8')

    def snapshot(self):
        with self.lock:
            return json.loads(json.dumps(self.config, ensure_ascii=False))

    def configure(self, data):
        if not isinstance(data.get('enabled'), bool):
            raise ValueError('enabled 값이 필요합니다.')
        enabled = data['enabled']
        goal = str(data.get('goal', '')).strip()
        if enabled and not 3 <= len(goal) <= 1000:
            raise ValueError('자동 실행 목표를 3~1000자로 입력하세요.')
        model = data.get('model','3b')
        if model not in ('0.5b','1.5b','3b','coder7b'):
            raise ValueError('지원하지 않는 모델입니다.')
        steps = clipped_int(data, 'steps', 8, 2, 12)
        interval = clipped_int(data, 'interval_minutes', 30, 10, 240)
        maximum = clipped_int(data, 'max_daily', 3, 1, 6)
        with self.lock:
            was_enabled = self.config['enabled']
            self.config.update({'enabled':enabled, 'goal':goal, 'model':model,
                               'steps':steps, 'interval_minutes':interval,
                               'max_daily':maximum, 'auto_tune':data.get('auto_tune',False) is True})
            # Enabling launches at the next scheduler tick, not a duplicate concurrent worker.
            if enabled and not was_enabled:
                self.config['last_run'] = None
            self._save()
            return self.snapshot()

    def tick(self, current=None):
        current = current or datetime.now().astimezone()
        with self.lock:
            c = self.config
            if not c['enabled'] or not c['goal']:
                return False
            today = current.date().isoformat()
            if c['day'] != today:
                c['day'] = today
                c['today_count'] = 0
            if c['today_count'] >= c['max_daily']:
                self._save()
                return False
            if c['last_run']:
                try:
                    last = datetime.fromisoformat(c['last_run'])
                    if current - last < timedelta(minutes=c['interval_minutes']):
                        return False
                except ValueError:
                    pass
            with self.manager.lock:
                if self.manager.active is not None:
                    return False
                last_job = self.manager.last
                if last_job and last_job['id'] != c['last_result_id']:
                    if last_job['type'] == 'agent' and isinstance(last_job['result'], dict):
                        c['previous_summary'] = last_job['result'].get('summary', '')[:1000]
                    c['last_result_id'] = last_job['id']
            is_tune = c['auto_tune'] and c['today_count'] > 0 and (c['today_count'] + 1) % 3 == 0
            task = 'tune' if is_tune else 'agent'
            payload = {'goal': c['goal'], 'steps': c['steps'], 'model': c['model'],
                       'context': '직전 작업 요약: '+c['previous_summary']+'\n기존 파일을 먼저 확인하고 이미 완료된 작업을 반복하지 마라.'}
            try:
                self.manager.begin(task,payload)
            except RuntimeError:
                return False
            c['today_count'] += 1
            c['last_run'] = current.isoformat(timespec='seconds')
            self._save()
            return True

    def loop(self):
        while True:
            try:
                self.tick()
            except Exception as exc:
                print('자동 실행 스케줄러 오류:', exc, flush=True)
            time.sleep(5)


PILOT = Autopilot(MANAGER)


class Handler(BaseHTTPRequestHandler):
    server_version = 'RecursiveLM/0.6'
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
            return self.send_json({**MANAGER.snapshot(), 'autopilot': PILOT.snapshot()})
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
        if path == '/api/agent/history':
            p = agent_core.STATE / 'history.jsonl'
            lines = p.read_text(encoding='utf-8').splitlines()[-30:] if p.exists() else []
            return self.send_json({'entries': [json.loads(x) for x in lines]})
        if path == '/api/agent/files':
            return self.send_json(agent_core.do_tool('list_files', {}))
        if path == '/api/agent/file':
            args = parse_qs(urlparse(self.path).query)
            try:
                file_name = args.get('path', [''])[0]
                content = agent_core.do_tool('read_file', {'path':file_name})
                return self.send_json(content)
            except (ValueError, OSError, UnicodeError, TypeError) as exc:
                return self.send_json({'error':str(exc)}, 400)
        if path == '/api/health':
            return self.send_json({'ok': True, 'version': '0.6'})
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
                model_key = data.get('model', '1.5b')
                if model_key not in ('0.5b', '1.5b', '3b', 'coder7b'):
                    raise ValueError('지원되지 않는 채팅 모델입니다.')
                with MANAGER.lock:
                    MANAGER.chosen_chat_model = model_key
                params = {'messages': messages, 'model': model_key,
                          'max_tokens': clipped_int(data, 'max_tokens', 256, 16, 640)}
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
            elif path == '/api/agent/start':
                goal = data.get('goal', '')
                if not isinstance(goal, str) or not 3 <= len(goal) <= 1000:
                    raise ValueError('목표는 3~1000자여야 합니다.')
                model = data.get('model', '3b')
                if model not in ('0.5b','1.5b','3b','coder7b'):
                    raise ValueError('지원되지 않는 모델입니다.')
                params = {'goal':goal, 'model':model, 'steps':clipped_int(data,'steps',8,2,12)}
                job_id = MANAGER.begin('agent', params)
            elif path == '/api/agent/tune':
                model = data.get('model','3b')
                if model not in ('0.5b','1.5b','3b','coder7b'):
                    raise ValueError('지원되지 않는 모델입니다.')
                job_id = MANAGER.begin('tune', {'model':model})
            elif path == '/api/agent/autopilot':
                return self.send_json({'autopilot': PILOT.configure(data)})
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
    threading.Thread(target=PILOT.loop, daemon=True, name='autopilot').start()
    try:
        server.serve_forever(poll_interval=0.2)
    except KeyboardInterrupt:
        print('서버 종료')
    finally:
        server.server_close()


if __name__ == '__main__':
    main()

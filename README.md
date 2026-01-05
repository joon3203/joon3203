- 👋 Hi, I’m @joon3203
- 👀 I’m interested in programming game or web and programming languages.
- 🌱 I’m currently learning python.
- 💞️ I’m looking to collaborate on .....
- 📫 How to reach me Best University in the world.

## Web Surfer AI — 딥러닝 기반 웹 서핑 요약기

`web_surfer_ai.py`는 DuckDuckGo로 웹을 검색하고, 읽어온 콘텐츠를 사전학습 요약 모델(`sshleifer/distilbart-cnn-12-6`)로 압축해 주는 간단한 에이전트입니다. 요약 결과와 출처는 로컬 지식 베이스(`data/knowledge_base.json`)에 누적되어, `--study` 옵션으로 스스로 복습할 수 있습니다.

### 준비

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### 사용법

```bash
python web_surfer_ai.py "검색하고 싶은 주제"
```

추가 옵션:

- `--max-results`: 검색 엔진에서 읽어올 최대 결과 수 (기본 5)
- `--max-documents`: 실제로 내용을 읽어 요약에 쓰는 문서 수 (기본 3)
- `--sentences`: 목표 요약 길이(문장 수) (기본 5)
- `--model`: 사용할 HuggingFace 요약 모델 (기본 `sshleifer/distilbart-cnn-12-6`)
- `--study`: 지금까지 쌓인 지식 베이스를 다시 요약해 스스로 복습

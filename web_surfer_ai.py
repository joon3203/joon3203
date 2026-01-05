from __future__ import annotations

import argparse
import json
from dataclasses import dataclass, field, asdict
from datetime import datetime
from pathlib import Path
from typing import Iterable, List, Sequence

import requests
from bs4 import BeautifulSoup
from duckduckgo_search import DDGS
from transformers import pipeline


DEFAULT_MODEL = "sshleifer/distilbart-cnn-12-6"
USER_AGENT = "WebSurferAI/1.0 (+https://github.com/joon3203)"
MAX_CHARS = 5000


@dataclass
class SearchDocument:
    title: str
    href: str
    snippet: str = ""
    body: str = ""


@dataclass
class KnowledgeEntry:
    query: str
    summary: str
    sources: List[str]
    timestamp: str
    model_name: str
    notes: List[str] = field(default_factory=list)


class WebSurferAI:
    def __init__(
        self,
        knowledge_path: Path | str = Path("data/knowledge_base.json"),
        model_name: str = DEFAULT_MODEL,
    ) -> None:
        self.knowledge_path = Path(knowledge_path)
        self.model_name = model_name
        self.summarizer = pipeline("summarization", model=model_name)
        self._knowledge: List[KnowledgeEntry] = self._load_knowledge()

    def _load_knowledge(self) -> List[KnowledgeEntry]:
        if not self.knowledge_path.exists():
            return []
        with self.knowledge_path.open("r", encoding="utf-8") as fp:
            raw_entries = json.load(fp)
        entries = [
            KnowledgeEntry(
                query=item["query"],
                summary=item["summary"],
                sources=item["sources"],
                timestamp=item["timestamp"],
                model_name=item.get("model_name", self.model_name),
                notes=item.get("notes", []),
            )
            for item in raw_entries
        ]
        return entries

    def _persist_knowledge(self) -> None:
        self.knowledge_path.parent.mkdir(parents=True, exist_ok=True)
        serializable = [asdict(entry) for entry in self._knowledge]
        with self.knowledge_path.open("w", encoding="utf-8") as fp:
            json.dump(serializable, fp, ensure_ascii=False, indent=2)

    def search_web(self, query: str, max_results: int = 5) -> List[SearchDocument]:
        docs: List[SearchDocument] = []
        with DDGS() as ddgs:
            for result in ddgs.text(query, max_results=max_results):
                docs.append(
                    SearchDocument(
                        title=result.get("title", ""),
                        href=result.get("href", ""),
                        snippet=result.get("body", ""),
                    )
                )
        return docs

    def _fetch(self, url: str) -> str:
        response = requests.get(url, headers={"User-Agent": USER_AGENT}, timeout=10)
        response.raise_for_status()
        return response.text

    def _clean_html(self, html: str) -> str:
        soup = BeautifulSoup(html, "html.parser")
        for tag in soup(["script", "style", "noscript"]):
            tag.decompose()
        text = " ".join(fragment.strip() for fragment in soup.stripped_strings)
        return text[:MAX_CHARS]

    def _summarize(self, text: str, target_sentences: int = 5) -> str:
        max_length = min(512, target_sentences * 60)
        min_length = max(30, target_sentences * 25 // 2)
        result = self.summarizer(
            text, max_length=max_length, min_length=min_length, do_sample=False
        )
        return result[0]["summary_text"]

    def _collect_documents(
        self, docs: Iterable[SearchDocument], max_documents: int
    ) -> Sequence[SearchDocument]:
        collected: List[SearchDocument] = []
        for doc in docs:
            if len(collected) >= max_documents:
                break
            if not doc.href:
                continue
            try:
                html = self._fetch(doc.href)
                body = self._clean_html(html)
            except Exception as exc:  # noqa: BLE001
                doc.body = f"(error fetching {doc.href}: {exc})"
                collected.append(doc)
                continue
            doc.body = body
            collected.append(doc)
        return collected

    def ask(
        self,
        query: str,
        max_results: int = 5,
        max_documents: int = 3,
        target_sentences: int = 5,
    ) -> KnowledgeEntry:
        results = self.search_web(query, max_results=max_results)
        documents = self._collect_documents(results, max_documents=max_documents)
        corpus = "\n\n".join(
            f"{doc.title}\n{doc.body or doc.snippet}" for doc in documents
        )
        summary = self._summarize(corpus, target_sentences=target_sentences)
        entry = KnowledgeEntry(
            query=query,
            summary=summary,
            sources=[doc.href for doc in documents if doc.href],
            timestamp=datetime.utcnow().isoformat() + "Z",
            model_name=self.model_name,
            notes=[doc.snippet for doc in documents if doc.snippet],
        )
        self._knowledge.append(entry)
        self._persist_knowledge()
        return entry

    def study(self, target_sentences: int = 5) -> KnowledgeEntry | None:
        if not self._knowledge:
            return None
        combined = "\n\n".join(
            f"{item.query}\n{item.summary}" for item in self._knowledge[-10:]
        )
        summary = self._summarize(combined, target_sentences=target_sentences)
        entry = KnowledgeEntry(
            query="Self-study recap",
            summary=summary,
            sources=["knowledge_base"],
            timestamp=datetime.utcnow().isoformat() + "Z",
            model_name=self.model_name,
            notes=["Aggregated from stored knowledge."],
        )
        self._knowledge.append(entry)
        self._persist_knowledge()
        return entry


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="웹서핑으로 정보를 모으고 요약하는 간단한 딥러닝 에이전트"
    )
    parser.add_argument("query", nargs="?", help="검색할 질문 또는 주제")
    parser.add_argument(
        "--max-results", type=int, default=5, help="검색에서 가져올 최대 결과 수"
    )
    parser.add_argument(
        "--max-documents",
        type=int,
        default=3,
        help="콘텐츠를 읽어올 실제 문서 수 (요약에 사용)",
    )
    parser.add_argument(
        "--sentences",
        type=int,
        default=5,
        help="요약 목표 문장 수 (모델 입력 길이에 변환)",
    )
    parser.add_argument(
        "--model",
        default=DEFAULT_MODEL,
        help="HuggingFace 사전학습 요약 모델 이름",
    )
    parser.add_argument(
        "--study",
        action="store_true",
        help="지식 베이스에 쌓인 내용을 다시 요약하여 스스로 학습",
    )
    parser.add_argument(
        "--knowledge-path",
        default=Path("data/knowledge_base.json"),
        type=Path,
        help="지식 베이스가 저장될 경로",
    )
    return parser


def main() -> None:
    parser = build_arg_parser()
    args = parser.parse_args()

    agent = WebSurferAI(
        knowledge_path=args.knowledge_path,
        model_name=args.model,
    )

    if args.study:
        recap = agent.study(target_sentences=args.sentences)
        if recap is None:
            print("아직 학습할 기록이 없습니다.")
        else:
            print("\n=== 🧠 자체 복습 요약 ===\n")
            print(recap.summary)
            print("\n출처:", ", ".join(recap.sources))
        return

    if not args.query:
        parser.error("query가 필요합니다. 예: python web_surfer_ai.py \"양자컴퓨팅\"")

    entry = agent.ask(
        query=args.query,
        max_results=args.max_results,
        max_documents=args.max_documents,
        target_sentences=args.sentences,
    )

    print("\n=== 🌐 웹서핑 요약 ===\n")
    print(entry.summary)
    print("\n출처:")
    for source in entry.sources:
        print(f"- {source}")


if __name__ == "__main__":
    main()

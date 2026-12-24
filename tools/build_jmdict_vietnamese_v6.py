#!/usr/bin/env python3
"""Create a lossless editorial workbench from MINAMI Japanese/Vietnamese V5 data.

V6 is an editorial layer only. It never edits V3/V4/V5, the source SQLite DB,
JMdict, or production app assets. Nothing is approved automatically.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from collections import Counter
from pathlib import Path
from typing import Any


INPUTS = (
    ("tier_a_direct_label_review.jsonl", "A_direct_label_first"),
    ("tier_b_anchored_gloss_quarantine.jsonl", "B_anchored_gloss_review"),
    ("unknown_provenance_quarantine.jsonl", "unknown_provenance"),
)


def read_jsonl(path: Path) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    with path.open("r", encoding="utf-8") as stream:
        for line_no, line in enumerate(stream, 1):
            if not line.strip():
                continue
            try:
                value = json.loads(line)
            except json.JSONDecodeError as exc:
                raise SystemExit(f"JSON lỗi tại {path}:{line_no}: {exc}") from exc
            if not isinstance(value, dict):
                raise SystemExit(f"Bản ghi không phải object tại {path}:{line_no}")
            rows.append(value)
    return rows


def canonical(value: Any) -> str:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def stable_id(headword: str, seq: Any, index: int, raw: dict[str, Any]) -> str:
    seed = f"{headword}\0{seq}\0{index}\0{canonical(raw)}"
    return hashlib.sha256(seed.encode("utf-8")).hexdigest()[:16]


def make_editorial_record(item: dict[str, Any], tier: str) -> dict[str, Any]:
    source_record = item.get("source_record") or {}
    original_meanings = source_record.get("meanings", [])
    candidates = item.get("meaning_candidates", [])
    examples = item.get("example_candidates_separated", [])

    if not isinstance(original_meanings, list):
        raise SystemExit(f"Nghĩa gốc không phải danh sách: {item.get('headword')}")
    if not isinstance(candidates, list) or not isinstance(examples, list):
        raise SystemExit(f"Ứng viên/ví dụ không phải danh sách: {item.get('headword')}")

    # Strong lossless check: compare complete original objects, not just text.
    reconstructed = Counter(canonical(x) for x in candidates + examples)
    original = Counter(canonical(x) for x in original_meanings)
    if reconstructed != original:
        raise SystemExit(
            "Dữ liệu gốc không khớp khi tái hợp candidates + examples: "
            f"{item.get('headword')}. Không tạo V6 để tránh mất dữ liệu."
        )

    headword = str(item.get("headword") or "")
    seq = item.get("jmdict_seq")
    editorial_candidates = []
    for index, candidate in enumerate(candidates):
        if not isinstance(candidate, dict):
            candidate = {"text": str(candidate)}
        editorial_candidates.append({
            "candidate_id": stable_id(headword, seq, index, candidate),
            "original_text": candidate.get("text", ""),
            "original_record": candidate,
            "provenance_tier": candidate.get("provenance_tier"),
            "evidence": candidate.get("evidence", []),
            "editorial_status": "pending",
            "edited_text_vi": None,
            "reviewer_note": "",
        })

    return {
        "schema_version": 6,
        "headword": headword,
        "kanji": item.get("kanji", []),
        "readings": item.get("readings", []),
        "jmdict_seq": seq,
        "source": source_record.get("source"),
        "source_status": source_record.get("status"),
        "source_review_priority": item.get("review_priority"),
        "source_tier": tier,
        "editorial_status": "pending",
        "editorial_candidates": editorial_candidates,
        "examples_preserved": examples,
        "original_meanings_preserved": original_meanings,
        "source_record": source_record,
        "editorial_notes": [
            "Chưa có nghĩa nào được tự động duyệt.",
            "Tier A/B chỉ mô tả nguồn liên kết, không chứng minh bản dịch đúng.",
            "Giữ nguyên toàn bộ bản ghi nguồn, ứng viên và ví dụ để truy xuất.",
        ],
    }


def write_jsonl(path: Path, rows: list[dict[str, Any]]) -> None:
    with path.open("w", encoding="utf-8", newline="\n") as stream:
        for row in rows:
            stream.write(json.dumps(row, ensure_ascii=False) + "\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=Path("minami_japanese_normalized_v5"))
    parser.add_argument("--out", type=Path, default=Path("minami_japanese_normalized_v6"))
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    if args.input.resolve() == args.out.resolve():
        raise SystemExit("Thư mục V6 phải khác thư mục đầu vào V5.")

    expected = [args.input / name for name, _ in INPUTS]
    missing = [str(path) for path in expected if not path.is_file()]
    if missing:
        raise SystemExit("Thiếu file V5 bắt buộc:\n" + "\n".join(missing))

    output_names = ("editorial_workbench.jsonl", "audit.json")
    if args.out.exists() and any((args.out / name).exists() for name in output_names):
        if not args.overwrite:
            raise SystemExit(
                f"Đầu ra đã tồn tại trong {args.out}. "
                "Dùng --overwrite để tạo lại; V5 không bị sửa."
            )

    workbench: list[dict[str, Any]] = []
    tier_counts: dict[str, int] = {}
    source_meaning_count = 0
    candidate_count = 0
    example_count = 0

    for filename, tier in INPUTS:
        rows = read_jsonl(args.input / filename)
        tier_counts[tier] = len(rows)
        for item in rows:
            record = make_editorial_record(item, tier)
            workbench.append(record)
            source_meaning_count += len(record["original_meanings_preserved"])
            candidate_count += len(record["editorial_candidates"])
            example_count += len(record["examples_preserved"])

    workbench.sort(key=lambda row: (
        row.get("headword") or "",
        str(row.get("jmdict_seq") or ""),
        row.get("source_tier") or "",
    ))

    args.out.mkdir(parents=True, exist_ok=True)
    write_jsonl(args.out / "editorial_workbench.jsonl", workbench)

    audit = {
        "normalizer_version": 6,
        "purpose": "lossless_editorial_workbench_not_semantic_validation",
        "input_directory": str(args.input),
        "output_directory": str(args.out),
        "input_files": [name for name, _ in INPUTS],
        "records_by_tier": tier_counts,
        "total_editorial_records": len(workbench),
        "original_meaning_records_preserved": source_meaning_count,
        "candidate_records_pending_review": candidate_count,
        "example_records_preserved": example_count,
        "all_editorial_records_pending": all(
            row["editorial_status"] == "pending" for row in workbench
        ),
        "approved_meanings_created": 0,
        "source_v5_modified": False,
        "source_v4_modified": False,
        "source_database_modified": False,
        "jmdict_modified": False,
        "production_assets_modified": False,
        "notes": [
            "V6 adds an editorial schema without changing V5 source files.",
            "Complete original source records and meaning objects are preserved.",
            "Examples remain separately available and are also traceable in source_record.",
            "Every candidate starts pending; no semantic auto-approval or auto-translation occurs.",
            "A/B tiers are provenance categories, not translation-quality scores.",
            "Review licensing before redistributing any source-derived content.",
        ],
    }
    (args.out / "audit.json").write_text(
        json.dumps(audit, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(audit, ensure_ascii=False, indent=2))
    print(f"\nĐã tạo V6 riêng tại: {args.out.resolve()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

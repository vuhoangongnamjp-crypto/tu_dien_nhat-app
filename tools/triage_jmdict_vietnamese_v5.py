#!/usr/bin/env python3
"""Conservatively triage grouped JMdict Vietnamese candidates without deleting data.

This is a review-preparation step, NOT a semantic validator or auto-approver.
It reads V4 JSONL and writes separate A-review, B-quarantine, and unknown files.
Every output item embeds the complete original V4 record.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any


def is_example(text: str) -> bool:
    value = text.strip()
    return value.startswith("=") and "+:" in value


def make_item(record: dict[str, Any]) -> dict[str, Any]:
    meanings = record.get("meanings", [])
    if not isinstance(meanings, list):
        meanings = []

    examples = []
    meaning_candidates = []
    for meaning in meanings:
        text = meaning.get("text", "") if isinstance(meaning, dict) else ""
        if is_example(text):
            examples.append(meaning)
        else:
            meaning_candidates.append(meaning)

    return {
        "headword": record.get("headword"),
        "kanji": record.get("kanji", []),
        "readings": record.get("readings", []),
        "jmdict_seq": record.get("jmdict_seq"),
        "review_priority": record.get("review_priority"),
        "review_status": "needs_review",
        "meaning_candidates": meaning_candidates,
        "example_candidates_separated": examples,
        "source_record": record,
        "notes": [
            "No candidate is semantically verified or approved.",
            "A/B is source-linkage provenance only, not semantic confidence.",
            "The complete original V4 record is preserved in source_record.",
        ],
    }


def write_jsonl(path: Path, rows: list[dict[str, Any]]) -> None:
    with path.open("w", encoding="utf-8", newline="\n") as f:
        for row in rows:
            f.write(json.dumps(row, ensure_ascii=False) + "\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=Path("minami_japanese_normalized_v4"))
    parser.add_argument("--out", type=Path, default=Path("minami_japanese_normalized_v5"))
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    source = args.input / "japanese_entries_grouped_needs_review.jsonl"
    if not source.is_file():
        raise SystemExit(f"Không tìm thấy file đầu vào: {source}")

    output_names = [
        "tier_a_direct_label_review.jsonl",
        "tier_b_anchored_gloss_quarantine.jsonl",
        "unknown_provenance_quarantine.jsonl",
        "audit.json",
    ]
    if args.out.exists() and any((args.out / name).exists() for name in output_names):
        if not args.overwrite:
            raise SystemExit(
                f"Đầu ra đã tồn tại trong {args.out}. "
                "Dùng --overwrite nếu muốn tạo lại; dữ liệu đầu vào không bị sửa."
            )

    args.out.mkdir(parents=True, exist_ok=True)
    tier_a: list[dict[str, Any]] = []
    tier_b: list[dict[str, Any]] = []
    unknown: list[dict[str, Any]] = []
    input_records = 0
    input_meanings = 0
    example_items = 0

    with source.open("r", encoding="utf-8") as f:
        for line_number, line in enumerate(f, 1):
            if not line.strip():
                continue
            try:
                record = json.loads(line)
            except json.JSONDecodeError as exc:
                raise SystemExit(f"JSON lỗi tại dòng {line_number}: {exc}") from exc
            if not isinstance(record, dict):
                raise SystemExit(f"Bản ghi dòng {line_number} không phải object JSON")

            input_records += 1
            meanings = record.get("meanings", [])
            if isinstance(meanings, list):
                input_meanings += len(meanings)
                example_items += sum(
                    1 for m in meanings
                    if isinstance(m, dict) and is_example(str(m.get("text", "")))
                )

            item = make_item(record)
            priority = record.get("review_priority")
            if priority == "A_direct_label_first":
                tier_a.append(item)
            elif priority == "B_anchored_gloss_review":
                tier_b.append(item)
            else:
                unknown.append(item)

    write_jsonl(args.out / output_names[0], tier_a)
    write_jsonl(args.out / output_names[1], tier_b)
    write_jsonl(args.out / output_names[2], unknown)

    audit = {
        "normalizer_version": 5,
        "purpose": "conservative_review_triage_not_semantic_validation",
        "input_file": str(source),
        "output_directory": str(args.out),
        "input_group_records": input_records,
        "input_meaning_items": input_meanings,
        "example_items_separated_for_display": example_items,
        "tier_a_groups_for_manual_review": len(tier_a),
        "tier_b_groups_quarantined_for_manual_review": len(tier_b),
        "unknown_provenance_groups_quarantined": len(unknown),
        "all_input_groups_accounted_for": len(tier_a) + len(tier_b) + len(unknown) == input_records,
        "source_v4_modified": False,
        "source_database_modified": False,
        "jmdict_modified": False,
        "meanings_auto_approved": 0,
        "meaning_text_deleted": 0,
        "notes": [
            "Tier A is prioritized for manual review; it is NOT automatically correct.",
            "Tier B is quarantined because anchored English glosses can carry unrelated Vietnamese meanings.",
            "Example-like rows beginning with '=' and containing '+:' are separated from meaning candidates but preserved.",
            "Every output row contains the full original V4 object in source_record.",
            "No semantic filtering, translation, deduplication, or deletion is performed.",
            "All candidates remain unverified and are not production-ready.",
            "License compatibility and redistribution rights remain unreviewed.",
        ],
    }
    (args.out / "audit.json").write_text(
        json.dumps(audit, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(audit, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

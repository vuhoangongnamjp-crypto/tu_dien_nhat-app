#!/usr/bin/env python3
"""Group and deduplicate v3 Japanese/Vietnamese candidates without losing evidence.

This is a lossless review-preparation step, NOT an automatic semantic translator.
It reads only the v3 JSONL exports and writes a separate v4 directory. It never
opens or modifies the source SQLite database or JMdict archive.
"""
from __future__ import annotations

import argparse
import json
import re
import unicodedata
from collections import defaultdict
from pathlib import Path


def norm(value: str) -> str:
    value = unicodedata.normalize("NFKC", value or "").casefold().strip()
    return re.sub(r"\s+", " ", value)


def read_jsonl(path: Path):
    if not path.exists():
        return []
    rows = []
    with path.open(encoding="utf-8") as stream:
        for line_no, line in enumerate(stream, 1):
            if not line.strip():
                continue
            try:
                rows.append(json.loads(line))
            except json.JSONDecodeError as exc:
                raise SystemExit(f"JSONL lỗi tại {path}:{line_no}: {exc}")
    return rows


def write_jsonl(path: Path, rows):
    with path.open("w", encoding="utf-8") as stream:
        for row in rows:
            stream.write(json.dumps(row, ensure_ascii=False) + "\n")


def entry_key(row):
    return (
        str(row.get("jmdict_seq") or ""),
        str(row.get("headword") or row.get("source_word") or ""),
    )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", default="minami_japanese_normalized_v3")
    parser.add_argument("--out", default="minami_japanese_normalized_v4")
    args = parser.parse_args()

    source = Path(args.input)
    output = Path(args.out)
    candidate_path = source / "japanese_candidates_needs_review.jsonl"
    review_path = source / "japanese_review_queue.jsonl"

    if not candidate_path.is_file() or not review_path.is_file():
        raise SystemExit(
            "Không tìm thấy đủ hai file JSONL của v3. "
            "Hãy kiểm tra thư mục --input."
        )
    if source.resolve() == output.resolve():
        raise SystemExit("Thư mục đầu ra phải khác thư mục đầu vào.")

    candidates = read_jsonl(candidate_path)
    reviews = read_jsonl(review_path)
    output.mkdir(parents=True, exist_ok=True)

    grouped = {}
    raw_candidate_count = len(candidates)
    duplicate_candidate_count = 0

    for row in candidates:
        key = entry_key(row)
        if not key[0]:
            # Keep malformed/unanchored records visible in a separate bucket.
            key = ("UNANCHORED", key[1] or str(len(grouped)))
        if key not in grouped:
            grouped[key] = {
                "headword": row.get("headword") or row.get("source_word") or "",
                "kanji": row.get("kanji", []),
                "readings": row.get("readings", []),
                "jmdict_seq": row.get("jmdict_seq"),
                "review_priority": "B_anchored_gloss_needs_semantic_review",
                "meanings": [],
                "status": "needs_review",
                "source": row.get("source", "NhatViet"),
            }

        group = grouped[key]
        text = str(row.get("meaning_vi_candidate") or "").strip()
        if not text:
            continue
        evidence_type = row.get("match_type") or "unknown"
        source_label = row.get("matched_source_label") or row.get("label") or ""
        identity = (norm(text), evidence_type, norm(source_label))

        existing = None
        for meaning in group["meanings"]:
            if meaning["_identity"] == identity:
                existing = meaning
                break

        evidence = {
            "source_label": source_label,
            "match_type": evidence_type,
            "source": row.get("source", "NhatViet"),
        }
        if existing:
            duplicate_candidate_count += 1
            if evidence not in existing["evidence"]:
                existing["evidence"].append(evidence)
        else:
            group["meanings"].append({
                "text": text,
                "provenance_tier": (
                    "A_direct_japanese_label"
                    if evidence_type == "exact_at_kanji_or_reading_label"
                    else "B_japanese_anchor_plus_jmdict_gloss"
                ),
                "evidence": [evidence],
                "status": "needs_review",
                "_identity": identity,
            })

    grouped_rows = []
    for group in grouped.values():
        tiers = {m["provenance_tier"] for m in group["meanings"]}
        if "A_direct_japanese_label" in tiers:
            group["review_priority"] = "A_direct_label_first"
        else:
            group["review_priority"] = "B_anchored_gloss_review"
        for meaning in group["meanings"]:
            meaning.pop("_identity", None)
        group["meanings"].sort(
            key=lambda item: (
                0 if item["provenance_tier"] == "A_direct_japanese_label" else 1,
                norm(item["text"]),
            )
        )
        group["meaning_count"] = len(group["meanings"])
        grouped_rows.append(group)

    grouped_rows.sort(key=lambda row: (
        row.get("headword", ""),
        row.get("jmdict_seq") or "",
    ))

    # Group unresolved evidence, preserving every distinct source text.
    grouped_reviews = {}
    for row in reviews:
        key = (
            str(row.get("source_word") or ""),
            str(row.get("jmdict_seq") or ""),
            str(row.get("reason") or ""),
            str(row.get("label") or row.get("japanese_label") or ""),
        )
        if key not in grouped_reviews:
            grouped_reviews[key] = {
                "source_word": key[0],
                "jmdict_seq": key[1] or None,
                "reason": key[2],
                "label": key[3] or None,
                "source_evidence": [],
                "status": "needs_review",
            }
        item = grouped_reviews[key]
        evidence = {
            "source_text": row.get("source_text", ""),
            "candidate_jmdict_sequences": row.get("candidate_jmdict_sequences"),
        }
        if evidence not in item["source_evidence"]:
            item["source_evidence"].append(evidence)

    grouped_review_rows = list(grouped_reviews.values())
    grouped_review_rows.sort(key=lambda row: (
        row.get("source_word", ""),
        row.get("reason", ""),
        row.get("label") or "",
    ))

    write_jsonl(output / "japanese_entries_grouped_needs_review.jsonl", grouped_rows)
    write_jsonl(output / "japanese_review_queue_grouped.jsonl", grouped_review_rows)

    direct_groups = sum(
        1 for row in grouped_rows
        if row["review_priority"] == "A_direct_label_first"
    )
    anchored_groups = len(grouped_rows) - direct_groups
    audit = {
        "normalizer_version": 4,
        "input_directory": str(source),
        "raw_candidate_records": raw_candidate_count,
        "grouped_jmdict_entries": len(grouped_rows),
        "direct_label_groups": direct_groups,
        "anchored_english_gloss_groups": anchored_groups,
        "duplicate_candidate_records_collapsed": duplicate_candidate_count,
        "raw_review_records": len(reviews),
        "grouped_review_records": len(grouped_review_rows),
        "candidate_meaning_items_after_grouping": sum(
            row["meaning_count"] for row in grouped_rows
        ),
        "status": "grouped_for_review_not_semantically_verified",
        "source_database_modified": False,
        "jmdict_modified": False,
        "v3_files_modified": False,
        "notes": [
            "This version groups candidate records by JMdict sequence and headword.",
            "Duplicate candidate text is collapsed only when its provenance label and match type also match.",
            "Original candidate text and source evidence are preserved; no Vietnamese meaning is deleted by semantic rules.",
            "Tier A/B describes source-linkage provenance, not proof that the Vietnamese meaning is correct.",
            "All meanings remain needs_review and are not production-ready.",
            "This workflow does not establish redistribution license compatibility."
        ]
    }
    (output / "audit.json").write_text(
        json.dumps(audit, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(json.dumps(audit, ensure_ascii=False, indent=2))
    print(f"\nĐã tạo kết quả v4 riêng tại: {output.resolve()}")


if __name__ == "__main__":
    main()

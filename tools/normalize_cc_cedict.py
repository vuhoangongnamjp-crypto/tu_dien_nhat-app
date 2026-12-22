#!/usr/bin/env python3
"""Loss-preserving CC-CEDICT normalizer for MINAMI."""

import argparse
import csv
import hashlib
import json
import re
from collections import Counter
from pathlib import Path

PATTERN = re.compile(
    r"^(\S+)\s+(\S+)\s+\[([^\]]+)\]\s+/(.*)/$"
)

LICENSE = "CC BY-SA 4.0"
SOURCE = "CC-CEDICT / MDBG"


def stable_id(traditional, simplified, pinyin):
    raw = "\x1f".join((traditional, simplified, pinyin))
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True)
    parser.add_argument("--output-dir", required=True)
    args = parser.parse_args()

    source_path = Path(args.input).expanduser()
    output_dir = Path(args.output_dir).expanduser()
    output_dir.mkdir(parents=True, exist_ok=True)

    if not source_path.is_file():
        raise SystemExit(f"Không tìm thấy file nguồn: {source_path}")

    entries = []
    invalid = []
    metadata = {}
    pair_counts = Counter()
    exact_counts = Counter()
    pinyin_values = set()
    traditional_values = set()
    simplified_values = set()
    multi_gloss_count = 0
    total = 0

    with source_path.open(encoding="utf-8") as source:
        for line_no, raw_line in enumerate(source, 1):
            line = raw_line.strip()

            if not line:
                continue

            if line.startswith("#"):
                if line.startswith("#! ") and "=" in line:
                    key, value = line[3:].split("=", 1)
                    metadata[key.strip()] = value.strip()
                continue

            total += 1
            match = PATTERN.match(line)

            if not match:
                invalid.append({
                    "line": line_no,
                    "content": line
                })
                continue

            traditional, simplified, pinyin, raw_meanings = match.groups()

            glosses = [
                gloss.strip()
                for gloss in raw_meanings.split("/")
                if gloss.strip()
            ]

            if len(glosses) > 1:
                multi_gloss_count += 1

            pair = (traditional, simplified)
            exact = (traditional, simplified, pinyin)

            pair_counts[pair] += 1
            exact_counts[exact] += 1
            traditional_values.add(traditional)
            simplified_values.add(simplified)
            pinyin_values.add(pinyin)

            entries.append({
                "id": stable_id(traditional, simplified, pinyin),
                "traditional": traditional,
                "simplified": simplified,
                "pinyin": pinyin,
                "meaning_en_raw": raw_meanings,
                "glosses_en": glosses,
                "meaning_vi": [],
                "examples": [],
                "review_status": "pending_translation",
                "source": SOURCE,
                "source_line": line_no,
                "license": LICENSE
            })

    jsonl_path = output_dir / "cedict_normalized.jsonl"
    with jsonl_path.open("w", encoding="utf-8") as out:
        for entry in entries:
            out.write(json.dumps(entry, ensure_ascii=False) + "\n")

    duplicate_path = output_dir / "duplicate_traditional_simplified.csv"
    with duplicate_path.open("w", encoding="utf-8-sig", newline="") as out:
        writer = csv.writer(out)
        writer.writerow([
            "traditional", "simplified", "occurrences"
        ])
        for (traditional, simplified), count in pair_counts.items():
            if count > 1:
                writer.writerow([traditional, simplified, count])

    invalid_path = output_dir / "invalid_rows.json"
    invalid_path.write_text(
        json.dumps(invalid, ensure_ascii=False, indent=2),
        encoding="utf-8"
    )

    audit = {
        "normalizer_version": 1,
        "purpose": "loss_preserving_normalization",
        "source": SOURCE,
        "source_file": source_path.name,
        "source_metadata": metadata,
        "license": LICENSE,
        "total_source_rows": total,
        "valid_rows": len(entries),
        "invalid_rows": len(invalid),
        "unique_traditional_headwords": len(traditional_values),
        "unique_simplified_headwords": len(simplified_values),
        "unique_pinyin_strings": len(pinyin_values),
        "unique_traditional_simplified_pairs": len(pair_counts),
        "repeated_traditional_simplified_pairs": sum(
            count > 1 for count in pair_counts.values()
        ),
        "repeated_exact_traditional_simplified_pinyin": sum(
            count > 1 for count in exact_counts.values()
        ),
        "multi_gloss_entries": multi_gloss_count,
        "entries_exported": len(entries),
        "vietnamese_meanings_created": 0,
        "source_file_modified": False,
        "entries_removed": 0,
        "duplicate_entries_removed": 0
    }

    audit_path = output_dir / "audit_report.json"
    audit_path.write_text(
        json.dumps(audit, ensure_ascii=False, indent=2),
        encoding="utf-8"
    )

    print("===== MINAMI CC-CEDICT NORMALIZER V1 =====")
    print("Tổng dòng nguồn:", total)
    print("Dòng hợp lệ:", len(entries))
    print("Dòng lỗi:", len(invalid))
    print("Phồn thể duy nhất:", len(traditional_values))
    print("Giản thể duy nhất:", len(simplified_values))
    print("Pinyin duy nhất:", len(pinyin_values))
    print("Cặp phồn thể-giản thể lặp:", audit[
        "repeated_traditional_simplified_pairs"
    ])
    print("Bộ phồn thể-giản thể-Pinyin lặp:", audit[
        "repeated_exact_traditional_simplified_pinyin"
    ])
    print("Số mục có nhiều nghĩa:", multi_gloss_count)
    print("\nĐã xuất:")
    print(jsonl_path)
    print(duplicate_path)
    print(invalid_path)
    print(audit_path)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Build high-precision Vietnamese candidates for JMdict entries.

Only Japanese-kanji-labeled source blocks can become candidates. English-gloss-
labeled blocks are quarantined for manual review because their Vietnamese tails
may be translations of broad English dictionary senses, not the Japanese sense.
Neither input database nor JMdict is modified.
"""
from __future__ import annotations

import argparse
import gzip
import json
import re
import sqlite3
import unicodedata
import xml.etree.ElementTree as ET
from collections import defaultdict
from pathlib import Path

BRACE = re.compile(r"\\{([^{}]+)\\}")
VI_DIACRITICS = set("ăâđêôơưáàảãạấầẩẫậắằẳẵặéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừữựýỳỷỹỵ")


def norm(s: str) -> str:
    s = unicodedata.normalize("NFKC", s or "").casefold().strip()
    return re.sub(r"[^\\w]+", " ", s, flags=re.UNICODE).strip()


def has_japanese(s: str) -> bool:
    return any("\\u3040" <= c <= "\\u30ff" or "\\u4e00" <= c <= "\\u9fff" for c in s)


def has_vietnamese_diacritics(s: str) -> bool:
    return any(c in VI_DIACRITICS for c in s.casefold())


def parse_meaning_blocks(raw: str):
    matches = list(BRACE.finditer(raw or ""))
    for i, m in enumerate(matches):
        end = matches[i + 1].start() if i + 1 < len(matches) else len(raw)
        yield m.group(1).strip(), raw[m.end():end].strip()


def parse_jmdict(path: Path):
    index = defaultdict(dict)
    count = 0
    with gzip.open(path, "rb") as f:
        for _, elem in ET.iterparse(f, events=("end",)):
            if elem.tag != "entry":
                continue
            count += 1
            seq = elem.findtext("ent_seq", default="")
            kanji = [x.findtext("keb", default="") for x in elem.findall("k_ele")]
            readings = [x.findtext("reb", default="") for x in elem.findall("r_ele")]
            glosses = []
            for sense in elem.findall("sense"):
                for gloss in sense.findall("gloss"):
                    if gloss.text:
                        glosses.append(gloss.text.strip())
            record = {
                "jmdict_seq": seq,
                "kanji": list(dict.fromkeys(x for x in kanji if x)),
                "readings": list(dict.fromkeys(x for x in readings if x)),
                "glosses": list(dict.fromkeys(glosses)),
            }
            for key in set(record["kanji"] + record["readings"]):
                index[key][seq] = record
            elem.clear()
    return index, count


def split_candidates(text: str):
    chunks = re.split(r"[;；\\n\\r]+", text or "")
    return [x.strip(" \\t,，。") for x in chunks if x.strip(" \\t,，。")]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--db", default="vn_ja_dictionary.db")
    ap.add_argument("--jmdict", default="JMdict.gz")
    ap.add_argument("--out", default="minami_japanese_normalized_v2")
    args = ap.parse_args()

    db_path, jm_path, out = Path(args.db), Path(args.jmdict), Path(args.out)
    if not db_path.is_file() or not jm_path.is_file():
        raise SystemExit("Không tìm thấy file đầu vào. Hãy chạy trong thư mục chứa DB và JMdict.gz.")
    out.mkdir(parents=True, exist_ok=True)

    index, jmdict_count = parse_jmdict(jm_path)
    con = sqlite3.connect(f"file:{db_path.resolve()}?mode=ro", uri=True)
    con.execute("PRAGMA query_only = ON")
    rows = con.execute("""
        SELECT w.word, m.meaning_text
        FROM words w
        JOIN meanings m ON m.word_id = w.id
        JOIN sources s ON s.id = m.source_id
        WHERE s.name = 'NhatViet'
        ORDER BY w.word, m.id
    """).fetchall()
    con.close()

    by_word = defaultdict(list)
    for word, raw in rows:
        by_word[word].append(raw or "")

    candidates, review = [], []
    matched_words = unmatched_words = english_blocks_quarantined = 0
    seen = set()

    for word, raw_values in by_word.items():
        entries = list(index.get(word, {}).values())
        if not entries:
            unmatched_words += 1
            review.append({
                "source_word": word,
                "reason": "not_found_in_jmdict",
                "source_text": raw_values,
                "status": "needs_review",
            })
            continue
        matched_words += 1

        for raw in raw_values:
            for label, tail in parse_meaning_blocks(raw):
                if not has_japanese(label):
                    english_blocks_quarantined += 1
                    review.append({
                        "source_word": word,
                        "label": label,
                        "reason": "english_gloss_tail_not_safe_for_automatic_vietnamese_mapping",
                        "source_text": tail,
                        "status": "needs_review",
                    })
                    continue

                # A Japanese label must identify exactly one JMdict entry for
                # this source key. Ambiguous readings are never fanned out.
                matches = [e for e in entries if label in e["kanji"]]
                if len(matches) != 1:
                    review.append({
                        "source_word": word,
                        "label": label,
                        "reason": "japanese_label_not_unique_for_source_key",
                        "candidate_jmdict_sequences": [e["jmdict_seq"] for e in matches],
                        "source_text": tail,
                        "status": "needs_review",
                    })
                    continue

                entry = matches[0]
                pieces = split_candidates(tail)
                vi = [p for p in pieces if has_vietnamese_diacritics(p)]
                if not vi:
                    review.append({
                        "source_word": word,
                        "jmdict_seq": entry["jmdict_seq"],
                        "label": label,
                        "reason": "kanji_label_matched_but_no_vietnamese_candidate",
                        "source_text": tail,
                        "status": "needs_review",
                    })
                    continue

                for meaning in vi:
                    key = (entry["jmdict_seq"], meaning.casefold())
                    if key in seen:
                        continue
                    seen.add(key)
                    candidates.append({
                        "headword": word,
                        "kanji": entry["kanji"],
                        "readings": entry["readings"],
                        "jmdict_seq": entry["jmdict_seq"],
                        "matched_source_label": label,
                        "match_type": "exact_japanese_kanji_label",
                        "meaning_vi_candidate": meaning,
                        "status": "needs_review",
                        "source": "NhatViet",
                    })

                unaccented = [p for p in pieces if not has_vietnamese_diacritics(p)]
                if unaccented:
                    review.append({
                        "source_word": word,
                        "jmdict_seq": entry["jmdict_seq"],
                        "label": label,
                        "reason": "unaccented_or_non_vietnamese_fragments",
                        "fragments": unaccented,
                        "status": "needs_review",
                    })

    def write_jsonl(path, records):
        with path.open("w", encoding="utf-8") as f:
            for rec in records:
                f.write(json.dumps(rec, ensure_ascii=False) + "\\n")

    write_jsonl(out / "japanese_candidates_needs_review.jsonl", candidates)
    write_jsonl(out / "japanese_review_queue.jsonl", review)

    audit = {
        "normalizer_version": 2,
        "jmdict_entries": jmdict_count,
        "source_unique_words": len(by_word),
        "source_rows": len(rows),
        "words_matched_to_jmdict": matched_words,
        "words_not_found_in_jmdict": unmatched_words,
        "candidate_meanings": len(candidates),
        "english_gloss_blocks_quarantined": english_blocks_quarantined,
        "review_items": len(review),
        "status": "high_precision_candidates_only_not_verified",
        "original_database_modified": False,
        "redistribution_license_review_required": True,
        "notes": [
            "Only exact Japanese kanji-label blocks can produce candidates.",
            "Vietnamese tails after English gloss labels are quarantined for manual review.",
            "Ambiguous reading-to-entry mappings are not automatically fanned out.",
            "All candidates remain needs_review and are not production-ready.",
            "This report does not establish source license compatibility or redistribution permission."
        ]
    }
    (out / "audit.json").write_text(json.dumps(audit, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(audit, ensure_ascii=False, indent=2))
    print(f"\\nĐã tạo kết quả riêng tại: {out.resolve()}")


if __name__ == "__main__":
    main()

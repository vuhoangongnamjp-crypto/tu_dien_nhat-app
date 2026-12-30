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

BRACE = re.compile(r"\{([^{}]+)\}")
VI_DIACRITICS = set("ăâđêôơưáàảãạấầẩẫậắằẳẵặéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừữựýỳỹỵ")


def norm(s: str) -> str:
    s = unicodedata.normalize("NFKC", s or "").casefold().strip()
    return re.sub(r"[^\w]+", " ", s, flags=re.UNICODE).strip()


def has_japanese(s: str) -> bool:
    return any("\u3040" <= c <= "\u30ff" or "\u4e00" <= c <= "\u9fff" for c in s)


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
    chunks = re.split(r"[;；\n\r]+", text or "")
    return [x.strip(" \t,，。") for x in chunks if x.strip(" \t,，。")]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--db", default="vn_ja_dictionary.db")
    ap.add_argument("--jmdict", default="JMdict.gz")
    ap.add_argument("--out", default="minami_japanese_normalized_v3")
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
    matched_words = unmatched_words = 0
    ambiguous_labels = english_label_mismatches = 0
    seen = set()

    def add_candidate(word, entry, source_label, meaning, match_type):
        key = (entry["jmdict_seq"], meaning.casefold())
        if key in seen:
            return
        seen.add(key)
        candidates.append({
            "headword": word,
            "kanji": entry["kanji"],
            "readings": entry["readings"],
            "jmdict_seq": entry["jmdict_seq"],
            "matched_source_label": source_label,
            "match_type": match_type,
            "meaning_vi_candidate": meaning,
            "status": "needs_review",
            "source": "NhatViet",
        })

    def vi_fragments(text):
        return [p for p in split_candidates(text) if has_vietnamese_diacritics(p)]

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
            # Format A: @Japanese-kanji-or-reading followed by direct Vietnamese text.
            at_marks = list(re.finditer(r"(?m)^\s*@([^\r\n]+)\s*", raw))
            for i, mark in enumerate(at_marks):
                label = mark.group(1).strip()
                stop = at_marks[i + 1].start() if i + 1 < len(at_marks) else len(raw)
                next_brace = BRACE.search(raw, mark.end(), stop)
                if next_brace:
                    stop = next_brace.start()
                tail = raw[mark.end():stop].strip()
                matched = [
                    e for e in entries
                    if label in e["kanji"] or label in e["readings"]
                ]
                if len(matched) == 1:
                    vi = vi_fragments(tail)
                    if vi:
                        for meaning in vi:
                            add_candidate(word, matched[0], label, meaning, "exact_at_kanji_or_reading_label")
                    else:
                        review.append({
                            "source_word": word, "label": label,
                            "jmdict_seq": matched[0]["jmdict_seq"],
                            "reason": "at_label_matched_but_no_vietnamese_candidate",
                            "source_text": tail, "status": "needs_review"
                        })
                else:
                    ambiguous_labels += 1
                    review.append({
                        "source_word": word, "label": label,
                        "candidate_jmdict_sequences": [e["jmdict_seq"] for e in matched],
                        "reason": "at_label_not_unique_or_not_found",
                        "source_text": tail, "status": "needs_review"
                    })

            # Format B: {Japanese label} then {English gloss} then Vietnamese tail.
            marks = list(BRACE.finditer(raw))
            current_entry = None
            current_jp_label = None
            for i, mark in enumerate(marks):
                label = mark.group(1).strip()
                tail_end = marks[i + 1].start() if i + 1 < len(marks) else len(raw)
                tail = raw[mark.end():tail_end].strip()

                if has_japanese(label):
                    matches = [
                        e for e in entries
                        if label in e["kanji"] or label in e["readings"]
                    ]
                    if len(matches) == 1:
                        current_entry = matches[0]
                        current_jp_label = label
                    else:
                        current_entry = None
                        current_jp_label = label
                        ambiguous_labels += 1
                        review.append({
                            "source_word": word, "label": label,
                            "candidate_jmdict_sequences": [e["jmdict_seq"] for e in matches],
                            "reason": "japanese_label_not_unique_or_not_found",
                            "source_text": tail, "status": "needs_review"
                        })
                    continue

                if current_entry is None:
                    review.append({
                        "source_word": word, "label": label,
                        "reason": "english_gloss_without_unique_japanese_anchor",
                        "source_text": tail, "status": "needs_review"
                    })
                    continue

                glosses = {norm(g) for g in current_entry["glosses"]}
                if norm(label) not in glosses:
                    english_label_mismatches += 1
                    review.append({
                        "source_word": word, "japanese_label": current_jp_label,
                        "jmdict_seq": current_entry["jmdict_seq"], "label": label,
                        "reason": "english_label_not_in_anchored_jmdict_entry",
                        "source_text": tail, "status": "needs_review"
                    })
                    continue

                vi = vi_fragments(tail)
                if not vi:
                    review.append({
                        "source_word": word, "japanese_label": current_jp_label,
                        "jmdict_seq": current_entry["jmdict_seq"], "label": label,
                        "reason": "anchored_gloss_has_no_vietnamese_candidate",
                        "source_text": tail, "status": "needs_review"
                    })
                    continue
                for meaning in vi:
                    add_candidate(
                        word, current_entry, current_jp_label,
                        meaning, "japanese_anchor_plus_exact_jmdict_gloss"
                    )

    def write_jsonl(path, records):
        with path.open("w", encoding="utf-8") as f:
            for rec in records:
                f.write(json.dumps(rec, ensure_ascii=False) + "\n")

    write_jsonl(out / "japanese_candidates_needs_review.jsonl", candidates)
    write_jsonl(out / "japanese_review_queue.jsonl", review)

    audit = {
        "normalizer_version": 3,
        "jmdict_entries": jmdict_count,
        "source_unique_words": len(by_word),
        "source_rows": len(rows),
        "words_matched_to_jmdict": matched_words,
        "words_not_found_in_jmdict": unmatched_words,
        "candidate_meanings": len(candidates),
        "ambiguous_japanese_labels": ambiguous_labels,
        "english_labels_not_matching_anchored_jmdict_entry": english_label_mismatches,
        "review_items": len(review),
        "status": "anchored_candidates_only_not_verified",
        "original_database_modified": False,
        "redistribution_license_review_required": True,
        "notes": [
            "Japanese kanji/reading labels anchor the source gloss group to a unique JMdict entry.",
            "English labels are accepted only when they match a gloss of that anchored entry.",
            "The Vietnamese tail can still contain broad or irrelevant translations and remains needs_review.",
            "Ambiguous Japanese labels are quarantined rather than assigned to multiple entries.",
            "All candidates require semantic review and are not production-ready.",
            "This report does not establish source license compatibility or redistribution permission."
        ]
    }
    (out / "audit.json").write_text(json.dumps(audit, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(audit, ensure_ascii=False, indent=2))
    print(f"\nĐã tạo kết quả riêng tại: {out.resolve()}")

if __name__ == "__main__":
    main()

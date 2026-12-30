#!/usr/bin/env python3
"""Validate MINAMI Chinese HSK assets and legacy compatibility (stdlib only)."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "chinese_hsk"
SCREEN = ROOT / "lib" / "screens" / "minami_chinese_lessons_screen.dart"
PROGRESS_KEY = "minami_chinese_lessons_completed_v1"
LEGACY_IDS = {"zh-basic-01", "zh-basic-02", "zh-basic-03", "zh-basic-04"}
TRADITIONAL = set("國語漢語學習書這裡兒說話車買賣氣醫師週會後來")

def fail(message):
    raise ValueError(message)

def read_json(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:
        fail(f"{path.relative_to(ROOT)}: invalid JSON: {exc}")

def check_text(value, label):
    if not isinstance(value, str) or not value.strip():
        fail(f"{label}: expected non-empty string")

def validate_lesson(item, level):
    required = {"id","level","script","titleVi","introduction","grammarNotes","vocabulary","examples","exercises"}
    review_metadata = {"verified","verification_source","needs_review","review_note"}
    if not isinstance(item, dict) or not required.issubset(item) or not set(item).issubset(required | review_metadata):
        fail(f"HSK {level}: lesson keys mismatch")
    if item["level"] != level or item["script"] != "Hans":
        fail(f"{item.get('id')}: level/script mismatch")
    if not re.fullmatch(r"zh-hsk[1-6]-[0-9]{2}", item["id"]):
        fail(f"invalid lesson id: {item['id']}")
    for key in ("titleVi","introduction"):
        check_text(item[key], f"{item['id']}.{key}")
    if not isinstance(item["grammarNotes"], list) or not 3 <= len(item["grammarNotes"]) <= 4:
        fail(f"{item['id']}: expected 3-4 Vietnamese grammar structures")
    for key in ("vocabulary","examples"):
        if not isinstance(item[key], list) or not item[key]:
            fail(f"{item['id']}: {key} must be non-empty")
        for word in item[key]:
            if set(word) != {"hanzi","pinyin","meaningVi"}:
                fail(f"{item['id']}: malformed {key} record")
            for field in ("hanzi","pinyin","meaningVi"):
                check_text(word[field], f"{item['id']}.{field}")
            if not any("\u3400" <= ch <= "\u9fff" for ch in word["hanzi"]):
                fail(f"{item['id']}: Hanzi missing")
            if any(ch in TRADITIONAL for ch in word["hanzi"]):
                fail(f"{item['id']}: possible Traditional character in Hans field")
    if len({word["hanzi"] for word in item["vocabulary"]}) != len(item["vocabulary"]):
        fail(f"{item['id']}: duplicate vocabulary item")
    if any("undefined" in json.dumps(example, ensure_ascii=False) for example in item["examples"]):
        fail(f"{item['id']}: unresolved placeholder in examples")
    for exercise in item["exercises"]:
        if not isinstance(exercise, dict) or set(exercise) != {"prompt","options","answerIndex"}:
            fail(f"{item['id']}: malformed exercise")
        if not isinstance(exercise["options"], list) or not 0 <= exercise["answerIndex"] < len(exercise["options"]):
            fail(f"{item['id']}: invalid exercise answer index")

def main():
    schema = read_json(ASSETS / "schema" / "lesson.schema.json")
    if schema.get("$schema") != "https://json-schema.org/draft/2020-12/schema":
        fail("schema must declare JSON Schema 2020-12")
    ids = set()
    hsk1 = read_json(ASSETS / "hsk1.json")
    if hsk1.get("level") != 1 or hsk1.get("script") != "Hans":
        fail("hsk1.json metadata mismatch")
    if len(hsk1.get("lessons", [])) != 16:
        fail("hsk1.json must contain exactly 16 supplemental lessons")
    for item in hsk1["lessons"]:
        validate_lesson(item, 1)
        if item["id"] in ids:
            fail(f"duplicate id: {item['id']}")
        ids.add(item["id"])
        if len(item["vocabulary"]) != 20 or len(item["examples"]) < 4 or len(item["exercises"]) < 15:
            fail(f"{item['id']}: expected 20 words, 4 examples and 15 exercises")
    hsk1_ids = set(ids)
    hsk2 = read_json(ASSETS / "hsk2.json")
    if hsk2.get("level") != 2 or hsk2.get("script") != "Hans":
        fail("hsk2.json metadata mismatch")
    if len(hsk2.get("lessons", [])) != 20:
        fail("hsk2.json must contain exactly 20 authored lessons")
    for item in hsk2["lessons"]:
        validate_lesson(item, 2)
        if item["id"] in ids:
            fail(f"duplicate id: {item['id']}")
        ids.add(item["id"])
        if len(item["vocabulary"]) != 20 or len(item["examples"]) < 4 or len(item["exercises"]) < 15:
            fail(f"{item['id']}: expected 20 words, 4 examples and 15 exercises")
    hsk3 = read_json(ASSETS / "hsk3.json")
    if hsk3.get("level") != 3 or hsk3.get("script") != "Hans":
        fail("hsk3.json metadata mismatch")
    if len(hsk3.get("lessons", [])) != 20:
        fail("hsk3.json must contain exactly 20 authored lessons")
    for item in hsk3["lessons"]:
        validate_lesson(item, 3)
        if item["id"] in ids:
            fail(f"duplicate id: {item['id']}")
        ids.add(item["id"])
        if len(item["vocabulary"]) != 20 or len(item["examples"]) < 4 or len(item["exercises"]) < 15:
            fail(f"{item['id']}: expected 20 words, 3-4 grammar structures, 4 examples and 15 exercises")
    hsk4 = read_json(ASSETS / "hsk4.json")
    if hsk4.get("level") != 4 or hsk4.get("script") != "Hans":
        fail("hsk4.json metadata mismatch")
    if len(hsk4.get("lessons", [])) != 20:
        fail("hsk4.json must contain exactly 20 authored lessons")
    for item in hsk4["lessons"]:
        validate_lesson(item, 4)
        if item["id"] in ids:
            fail(f"duplicate id: {item['id']}")
        ids.add(item["id"])
        if len(item["vocabulary"]) != 20 or len(item["examples"]) < 4 or len(item["exercises"]) < 15:
            fail(f"{item['id']}: expected 20 words, 4 examples and 15 exercises")
    for level in range(5, 7):
        data = read_json(ASSETS / f"hsk{level}.json")
        if data.get("level") != level or data.get("script") != "Hans":
            fail(f"hsk{level}.json metadata mismatch")
        if len(data.get("lessons", [])) != 20:
            fail(f"hsk{level}.json must contain exactly 20 authored lessons")
        for item in data["lessons"]:
            validate_lesson(item, level)
            if item["id"] in ids:
                fail(f"duplicate id: {item['id']}")
            ids.add(item["id"])
            if len(item["vocabulary"]) != 25 or len(item["examples"]) < 4 or len(item["exercises"]) < 20:
                fail(f"{item['id']}: expected 25 words, 4 examples and 20 exercises")
    source = SCREEN.read_text(encoding="utf-8")
    for legacy_id in LEGACY_IDS:
        if legacy_id not in source:
            fail(f"legacy lesson missing from Dart source: {legacy_id}")
    if PROGRESS_KEY not in source:
        fail("legacy SharedPreferences key changed or missing")
    for legacy_id in LEGACY_IDS:
        start = source.index("id: '" + legacy_id + "'")
        end = source.find("  _ChineseLesson(", start + 10)
        section = source[start:end if end >= 0 else len(source)]
        if section.count("_ChineseWord(") < 20 or not re.search(r"grammarNotes:\s*\[.{0,1200}?\]", section, re.S):
            fail(f"{legacy_id}: legacy lesson must retain its ID and include 20+ words plus grammar notes")
    combined_hsk1 = LEGACY_IDS | hsk1_ids
    if len(combined_hsk1) != 20 or len(hsk1_ids) != 16:
        fail(f"expected 20 unique HSK 1 lessons after legacy merge; got {len(combined_hsk1)}")
    if len(ids) != 116:
        fail(f"expected 116 unique supplemental HSK 1-6 lesson IDs; got {len(ids)}")

    # Advanced HSK 7–9 is one official combined band; MINAMI groups it internally.
    provenance = read_json(ASSETS / "hsk7_9_provenance.json")
    advanced_ids = set()
    advanced_pairs = set()
    advanced_source_ids = set()
    checkpoint_count = 0
    provenance_by_id = {lesson["id"]: lesson for lesson in provenance.get("lessons", [])}
    for level in range(7, 10):
        data = read_json(ASSETS / f"hsk{level}.json")
        if data.get("level") != level or data.get("script") != "Hans":
            fail(f"hsk{level}.json metadata mismatch")
        if len(data.get("lessons", [])) != 20:
            fail(f"hsk{level}.json must contain exactly 20 MINAMI internal advanced-stage lessons")
        for lesson_number, item in enumerate(data["lessons"], start=1):
            if not re.fullmatch(r"zh-hsk[7-9]-[0-9]{2}", item.get("id", "")):
                fail(f"invalid advanced lesson id: {item.get('id')}")
            if item.get("level") != level or item.get("script") != "Hans":
                fail(f"{item['id']}: advanced level/script mismatch")
            if item["id"] in advanced_ids:
                fail(f"duplicate advanced lesson id: {item['id']}")
            advanced_ids.add(item["id"])
            if not 3 <= len(item.get("grammarNotes", [])) <= 5:
                fail(f"{item['id']}: expected 3-5 grammar structures")
            if len(item.get("vocabulary", [])) != 25:
                fail(f"{item['id']}: expected exactly 25 vocabulary entries")
            lesson_pairs = set()
            for word in item["vocabulary"]:
                for field in ("hanzi", "pinyin", "meaningVi"):
                    check_text(word.get(field), f"{item['id']}.{field}")
                pair = word["hanzi"] + "|" + word["pinyin"]
                if pair in lesson_pairs:
                    fail(f"{item['id']}: duplicate Hanzi/pinyin pair {pair}")
                lesson_pairs.add(pair)
                if not any("\u3400" <= ch <= "\u9fff" for ch in word["hanzi"]):
                    fail(f"{item['id']}: Hanzi missing")
            if len(item.get("examples", [])) < 2:
                fail(f"{item['id']}: expected at least two examples")
            if item.get("verified") is not False or item.get("needs_review") is not True:
                fail(f"{item['id']}: advanced data must remain pending editorial verification")
            source_record = provenance_by_id.get(item["id"])
            if source_record is None or len(source_record.get("vocabulary", [])) != 25:
                fail(f"{item['id']}: missing 25-entry source provenance")
            source_by_pair = {
                word["hanzi"] + "|" + word["pinyin"]: word
                for word in source_record["vocabulary"]
            }
            for word in item["vocabulary"]:
                pair = word["hanzi"] + "|" + word["pinyin"]
                source_word = source_by_pair.get(pair)
                if source_word is None:
                    fail(f"{item['id']}: missing provenance for {pair}")
                if source_word.get("meaningVi") != word["meaningVi"]:
                    fail(f"{item['id']}: vocabulary does not match provenance for {pair}")
                if not source_word.get("source_id") or not (source_word.get("source_pdf_page") or source_word.get("source_row")):
                    fail(f"{item['id']}: missing official syllabus source ID/page for {pair}")
                if not source_word.get("dictionary_pinyin") or not source_word.get("dictionary_glosses"):
                    fail(f"{item['id']}: missing exact CVDICT reading/gloss provenance for {pair}")
                if word["meaningVi"] != "; ".join(source_word["dictionary_glosses"]):
                    fail(f"{item['id']}: Vietnamese meaning differs from recorded CVDICT glosses for {pair}")
                if source_word["source_id"] in advanced_source_ids:
                    fail(f"duplicate HSK 7–9 syllabus source ID: {source_word['source_id']}")
                advanced_source_ids.add(source_word["source_id"])
                if pair in advanced_pairs:
                    fail(f"duplicate HSK 7–9 Hanzi/pinyin pair: {pair}")
                advanced_pairs.add(pair)
            grammar_source = source_record.get("grammar", [])
            if len(grammar_source) != len(item["grammarNotes"]) or len(grammar_source) != 3:
                fail(f"{item['id']}: grammar source provenance count mismatch")
            for grammar in grammar_source:
                if not grammar.get("source_row") or grammar.get("pattern") not in " ".join(item["grammarNotes"]):
                    fail(f"{item['id']}: missing grammar source row/pattern provenance")
            if lesson_number >= 5:
                if len(item.get("exercises", [])) < 5:
                    fail(f"{item['id']}: expected at least five exercises")
                if not item.get("listeningText", "").strip() or not item.get("readingText", "").strip():
                    fail(f"{item['id']}: listeningText and readingText are required")
                examples = item["examples"]
                source_examples = source_record.get("examples", [])
                if len(examples) != len(source_examples) or len(examples) < 2:
                    fail(f"{item['id']}: reading example provenance count mismatch")
                for example, source_example in zip(examples, source_examples):
                    if example.get("hanzi") != source_example.get("hanzi"):
                        fail(f"{item['id']}: reading example does not match source grammar row")
                    if example.get("pinyin", "") or example.get("meaningVi", ""):
                        fail(f"{item['id']}: unsourced example pinyin/translation must remain blank")
                    if not source_example.get("source_row"):
                        fail(f"{item['id']}: missing example source row")
                if item["readingText"] != "\n".join(x["hanzi"] for x in source_examples):
                    fail(f"{item['id']}: readingText differs from sourced examples")
                if item["listeningText"] != source_examples[0]["hanzi"]:
                    fail(f"{item['id']}: listeningText differs from sourced example")
            if lesson_number % 5 == 0:
                checkpoint_count += 1
                if item.get("checkpointStartIndex") != 5 or not item.get("checkpointTitle"):
                    fail(f"{item['id']}: missing five-lesson checkpoint metadata")
                if len(item["exercises"]) != 15:
                    fail(f"{item['id']}: checkpoint must add ten questions after five lesson exercises")
                checkpoint = source_record.get("checkpoint", {})
                if checkpoint.get("checkpoint_start_index") != 5 or checkpoint.get("question_count") != 10:
                    fail(f"{item['id']}: checkpoint source metadata mismatch")
                if len(checkpoint.get("source_lesson_ids", [])) != 5:
                    fail(f"{item['id']}: checkpoint must cover the previous five lessons")
            elif lesson_number >= 5:
                if item.get("checkpointStartIndex") is not None or item.get("checkpointTitle") is not None:
                    fail(f"{item['id']}: unexpected checkpoint outside five-lesson boundary")
                if len(item["exercises"]) != 5:
                    fail(f"{item['id']}: expected exactly five lesson exercises")
            elif len(item.get("exercises", [])) < 4:
                fail(f"{item['id']}: original advanced lessons must retain their exercises")
    if len(advanced_ids) != 60 or len(provenance_by_id) != 60:
        fail("expected 60 unique advanced lessons with source provenance")
    if len(advanced_pairs) != 1500 or len(advanced_source_ids) != 1500:
        fail("expected 1,500 unique HSK 7–9 vocabulary pairs with unique syllabus source IDs")
    if checkpoint_count != 12:
        fail(f"expected 12 five-lesson review checkpoints; got {checkpoint_count}")

    print("PASS: JSON schema declaration, HSK level/script, Hanzi, Vietnamese explanations")
    print("PASS: HSK 1: 16 supplemental + 4 legacy lessons; all meet 20 words and 3-4 grammar structures")
    print("PASS: 20 authored HSK 2 lessons meet 20 words, 3-4 grammar structures, 4+ examples and 15+ exercises")
    print("PASS: 20 authored HSK 3 lessons meet 20 words, 3-4 grammar structures, 4+ examples and 15+ exercises")
    print("PASS: 20 authored HSK 4 lessons meet 20 words, 3-4 grammar structures, 4+ examples and 15+ exercises")
    print("PASS: HSK 5-6: 40 lessons meet 25 words, 3-4 grammar structures, 4+ examples and 20+ exercises")
    print("PASS: HSK 7–9: 60 internal lessons, 1,500 source-linked vocabulary entries, 3 grammar structures and 12 cumulative checkpoints; all remain pending review")
    print("PASS: HSK 7–9 official vocabulary/grammar source provenance, CVDICT exact-reading gloss provenance and non-verified review status")
    print("PASS: legacy IDs zh-basic-01..04 and progress key preserved")

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        sys.exit(1)

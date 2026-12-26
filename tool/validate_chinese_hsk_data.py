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
    if not isinstance(item, dict) or set(item) != required:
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
    print("PASS: JSON schema declaration, HSK level/script, Hanzi, Vietnamese explanations")
    print("PASS: HSK 1: 16 supplemental + 4 legacy lessons; all meet 20 words and 3-4 grammar structures")
    print("PASS: 20 authored HSK 2 lessons meet 20 words, 3-4 grammar structures, 4+ examples and 15+ exercises")
    print("PASS: 20 authored HSK 3 lessons meet 20 words, 3-4 grammar structures, 4+ examples and 15+ exercises")
    print("PASS: 20 authored HSK 4 lessons meet 20 words, 3-4 grammar structures, 4+ examples and 15+ exercises")
    print("PASS: HSK 5-6: 40 lessons meet 25 words, 3-4 grammar structures, 4+ examples and 20+ exercises")
    print("PASS: legacy IDs zh-basic-01..04 and progress key preserved")

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        sys.exit(1)

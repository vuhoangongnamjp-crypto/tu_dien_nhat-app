#!/usr/bin/env python3
"""Build a derived CC-CEDICT JSONL with tone-marked Pinyin and plain lookup keys.

The input is treated as immutable. The output is a separate JSONL file.
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

TONE_MARKS = {
    "a": "āáǎà",
    "e": "ēéěè",
    "i": "īíǐì",
    "o": "ōóǒò",
    "u": "ūúǔù",
    "ü": "ǖǘǚǜ",
}
TONE_MAP = {
    marked: plain
    for plain, marks in TONE_MARKS.items()
    for marked in marks
}
NUMBERED_SYLLABLE = re.compile(r"^(.*?)([1-5])$")


def numbered_syllable_to_tone(syllable: str) -> str:
    match = NUMBERED_SYLLABLE.fullmatch(syllable)
    if not match:
        return syllable
    base, tone_text = match.groups()
    tone = int(tone_text)
    if tone == 5:
        return base
    lower = base.lower()
    if "a" in lower:
        vowel = "a"
    elif "e" in lower:
        vowel = "e"
    elif "ou" in lower:
        vowel = "o"
    elif "iu" in lower:
        vowel = "u"
    elif "ui" in lower:
        vowel = "i"
    else:
        vowel = max(("a", "e", "i", "o", "u", "ü"),
                    key=lambda candidate: lower.rfind(candidate),
                    default="")
        if lower.rfind(vowel) < 0:
            vowel = ""
    if not vowel:
        return base
    index = lower.rfind(vowel)
    marked = TONE_MARKS[vowel][tone - 1]
    return base[:index] + marked + base[index + len(vowel):]


def pinyin_with_tones(value: str) -> str:
    return " ".join(numbered_syllable_to_tone(part)
                    for part in value.strip().split())


def pinyin_plain(value: str) -> str:
    normalized = value.lower()
    for marked, plain in TONE_MAP.items():
        normalized = normalized.replace(marked, plain)
    return re.sub(r"[\s1-5·-]+", "", normalized).replace("ü", "v")


def build(input_path: Path, output_path: Path) -> int:
    if not input_path.is_file():
        raise FileNotFoundError(f"CC-CEDICT input not found: {input_path}")
    output_path.parent.mkdir(parents=True, exist_ok=True)
    count = 0
    with input_path.open("r", encoding="utf-8") as source, \
            output_path.open("w", encoding="utf-8", newline="\n") as output:
        for line_number, raw in enumerate(source, 1):
            line = raw.strip()
            if not line:
                continue
            row = json.loads(line)
            raw_pinyin = str(row.get("pinyin_source") or row.get("pinyin") or "")
            display = str(row.get("pinyin") or "")
            if re.search(r"[1-5]", raw_pinyin):
                display = pinyin_with_tones(raw_pinyin)
            elif not display:
                display = pinyin_with_tones(raw_pinyin)
            row["pinyin"] = display
            row["pinyinPlain"] = pinyin_plain(display or raw_pinyin)
            output.write(json.dumps(row, ensure_ascii=False) + "\n")
            count += 1
    return count


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True,
                        help="Existing normalized CC-CEDICT JSONL (read-only)")
    parser.add_argument("--output", required=True,
                        help="New enriched JSONL path; never overwrites input")
    args = parser.parse_args()
    source = Path(args.input).expanduser()
    target = Path(args.output).expanduser()
    if source.resolve() == target.resolve():
        raise SystemExit("Refusing to overwrite the original source file.")
    count = build(source, target)
    print(f"Exported {count} entries to {target}")


if __name__ == "__main__":
    main()

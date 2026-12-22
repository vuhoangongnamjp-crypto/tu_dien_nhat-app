import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = (
    Path(__file__).resolve().parents[1]
    / "tools"
    / "normalize_cc_cedict.py"
)


class TestCCCEDICTNormalizer(unittest.TestCase):

    def test_preserves_all_entries_and_source(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "fixture.txt"
            output = root / "output"

            original = (
                "#! version=1\n"
                "傳統 传统 [chuan2 tong3] /tradition/traditional/\n"
                "行 行 [hang2] /row/line/\n"
                "行 行 [xing2] /to walk/to travel/\n"
                "INVALID ROW\n"
            )

            source.write_text(original, encoding="utf-8")

            subprocess.run(
                [
                    sys.executable,
                    str(SCRIPT),
                    "--input", str(source),
                    "--output-dir", str(output),
                ],
                check=True,
                capture_output=True,
                text=True,
            )

            rows = [
                json.loads(line)
                for line in (
                    output / "cedict_normalized.jsonl"
                ).read_text(encoding="utf-8").splitlines()
            ]

            audit = json.loads(
                (output / "audit_report.json").read_text(
                    encoding="utf-8"
                )
            )

            self.assertEqual(len(rows), 3)
            self.assertEqual(audit["valid_rows"], 3)
            self.assertEqual(audit["invalid_rows"], 1)
            self.assertEqual(
                audit["repeated_traditional_simplified_pairs"], 1
            )
            self.assertEqual(
                audit["repeated_exact_traditional_simplified_pinyin"], 0
            )

            self.assertEqual(
                rows[0]["glosses_en"],
                ["tradition", "traditional"]
            )

            self.assertEqual(
                {row["pinyin"] for row in rows if row["traditional"] == "行"},
                {"hang2", "xing2"}
            )

            self.assertTrue(
                all(row["review_status"] == "pending_translation"
                    for row in rows)
            )

            self.assertTrue(
                all(row["meaning_vi"] == [] for row in rows)
            )

            self.assertEqual(
                source.read_text(encoding="utf-8"),
                original
            )


if __name__ == "__main__":
    unittest.main(verbosity=2)

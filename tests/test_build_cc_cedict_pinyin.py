import importlib.util
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "tools" / "build_cc_cedict_pinyin.py"
SPEC = importlib.util.spec_from_file_location("build_cc_cedict_pinyin", SCRIPT)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class PinyinBuildTests(unittest.TestCase):
    def test_tone_marks(self):
        self.assertEqual(MODULE.pinyin_with_tones("ni3 hao3"), "nǐ hǎo")
        self.assertEqual(MODULE.pinyin_with_tones("zhong1 guo2"), "zhōng guó")
        self.assertEqual(MODULE.pinyin_with_tones("lü4"), "lǜ")

    def test_plain_key(self):
        self.assertEqual(MODULE.pinyin_plain("nǐ hǎo"), "nihao")
        self.assertEqual(MODULE.pinyin_plain("nǐ  hǎo"), "nihao")
        self.assertEqual(MODULE.pinyin_plain("lü4"), "lv")

    def test_build_preserves_source_and_adds_both_fields(self):
        import json
        import tempfile

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "source.jsonl"
            output = root / "derived" / "pinyin.jsonl"
            original = '{"traditional":"你好","simplified":"你好","pinyin":"ni3 hao3"}\n'
            source.write_text(original, encoding="utf-8")
            self.assertEqual(MODULE.build(source, output), 1)
            row = json.loads(output.read_text(encoding="utf-8"))
            self.assertEqual(row["pinyin"], "nǐ hǎo")
            self.assertEqual(row["pinyinPlain"], "nihao")
            self.assertEqual(source.read_text(encoding="utf-8"), original)


if __name__ == "__main__":
    unittest.main(verbosity=2)

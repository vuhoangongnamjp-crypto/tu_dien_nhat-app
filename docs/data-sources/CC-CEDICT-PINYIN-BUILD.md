# Build CC-CEDICT Pinyin lookup data

The CC-CEDICT source and existing normalized JSONL are read-only inputs. The builder writes a separate derived JSONL containing:

- `pinyin`: standard tone-marked Pinyin (for example `ni3 hao3` -> `nǐ hǎo`).
- `pinyinPlain`: lowercase, tone-free, whitespace-free lookup key (for example `nihao`).

The normalized data currently lives on the existing data branch. From the repository root, fetch it without merging or modifying that branch:

```bash
git fetch origin feature/minami-dictionary-data-upload
git show origin/feature/minami-dictionary-data-upload:assets/dictionaries/chinese/cedict_normalized.jsonl > /tmp/cedict_normalized.jsonl

python3 tools/build_cc_cedict_pinyin.py \
  --input /tmp/cedict_normalized.jsonl \
  --output assets/dictionaries/chinese/cedict_pinyin.jsonl
```

The script refuses to use the same path for input and output. Keep the original CC-CEDICT file and `cedict_normalized.jsonl` unchanged for provenance and comparison. The derived file is generated locally; do not replace the source file with it.

Run the regression tests:

```bash
python3 -m unittest discover -s tests -p 'test_*.py'
```

The Flutter reader remains backward-compatible: when an older record has no `pinyinPlain`, it derives the plain lookup key from its Pinyin field.

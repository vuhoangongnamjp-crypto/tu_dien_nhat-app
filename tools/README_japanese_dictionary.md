# MINAMI Japanese dictionary normalization

This utility creates a **separate candidate export** from the local Vietnamese-Japanese SQLite database and JMdict. It never writes to the source database and does not change the app's existing dictionary assets.

## Run on macOS

From the folder containing `vn_ja_dictionary.db` and `JMdict.gz`:

```bash
python3 ~/Desktop/tu_dien_nhat/tools/normalize_jmdict_vietnamese.py \
  --db vn_ja_dictionary.db \
  --jmdict JMdict.gz \
  --out minami_japanese_normalized
```

If the repository is not at `~/Desktop/tu_dien_nhat`, replace the script path with its actual location after downloading this branch.

The output folder contains:

- `japanese_candidates_needs_review.jsonl`: strict-label Vietnamese candidates, still marked `needs_review`.
- `japanese_review_queue.jsonl`: unmatched words, labels without Vietnamese candidates, and unaccented/ambiguous fragments.
- `audit.json`: counts and processing notes.

## Important safeguards

- Input SQLite is opened in read-only mode.
- JMdict matching uses exact Japanese headword/reading matches.
- Meaning labels must match a JMdict English gloss exactly after basic normalization, or a Kanji label must exactly match the entry's written form.
- Homophones and different Kanji entries are kept separate by JMdict sequence ID.
- The output is **not a verified dictionary** and must not be published as final Vietnamese meanings without human review.
- This script does not resolve licensing. Check the source database's actual license and JMdict attribution/share-alike obligations before redistribution.
- Do not replace `assets/dictionary.json` or remove any existing app data as part of this workflow.

## V4: lossless grouping for review

V4 is a separate post-processing step. It reads the V3 JSONL exports only; it does not reopen or modify the source SQLite database, JMdict archive, or V3 files.

From the same data folder, run:

```bash
python3 ~/Desktop/tu_dien_nhat/tools/group_jmdict_vietnamese_v4.py \
  --input minami_japanese_normalized_v3 \
  --out minami_japanese_normalized_v4
```

V4 creates:

- `japanese_entries_grouped_needs_review.jsonl`: one grouped record per JMdict sequence/headword, with distinct candidate meanings and their source evidence.
- `japanese_review_queue_grouped.jsonl`: unresolved review records grouped by source word, JMdict sequence, reason, and label.
- `audit.json`: input/output counts and safeguards.

V4 only groups records and collapses duplicates when the normalized Vietnamese text, source label, and match type all agree. It preserves candidate text and provenance. It does **not** decide whether a Vietnamese phrase is semantically correct. The A/B labels describe source-linkage provenance only; every meaning remains `needs_review`.

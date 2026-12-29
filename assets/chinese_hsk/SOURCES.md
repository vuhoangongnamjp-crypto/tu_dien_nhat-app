# MINAMI Chinese HSK 7–9 data sources

## Scope and level labels

The 2025 HSK 3.0 syllabus publishes Levels 7–9 as one combined advanced band (5,600 new vocabulary entries and 134 new grammar points). The three selectors shown in MINAMI are internal study stages only; they must not be described as three separate official vocabulary lists.

Official syllabus entry point: https://www.chinesetest.cn/syllabus

## Vocabulary and pinyin

- Source: HSK 3.0 vocabulary list, 2025-11 edition, advanced band 7–9.
- Official syllabus page: https://www.chinesetest.cn/syllabus
- Structured transcription with source IDs and PDF page numbers: https://github.com/uranbekanarbaev/hsk-3.0-vocabulary-dataset/tree/6859875bf3ba3b7209dee3b23171f893f7493776
- The Chinese forms and pinyin are matched to the source list. The MINAMI provenance file retains the source ID and PDF page for each displayed item.

## Vietnamese meanings

- Source: [CVDICT](https://github.com/ph0ngp/CVDICT), based on CC-CEDICT.
- License: [Creative Commons Attribution-ShareAlike 4.0 International](https://creativecommons.org/licenses/by-sa/4.0/).
- Meanings were matched by simplified Hanzi and exact pinyin reading. Up to the first three Vietnamese glosses are retained; cross-reference, variant-only, pronunciation-note and measure-word-note fragments are excluded. This dictionary attribution and share-alike license apply to the derived Vietnamese gloss data.

## Grammar

- Source: [ofou/hsk — official HSK query-system mirror](https://github.com/ofou/hsk), file `语法.csv`.
- The mirror README identifies the upstream source as the Chinese Tests Service HSK 3.0 query system: https://www.chinesetest.cn/syllabus
- Advanced grammar rows are retained by source row number in `hsk7_9_provenance.json`.

## Verification status

All HSK 7–9 lessons remain `verified: false` and `needs_review: true` until Vietnamese grammar explanations, example sentences, and quiz wording receive editorial review. Source matching does not by itself certify every pedagogical explanation.

# HSK 7–9 content sources and review policy

## Current scope

- The official 2025 HSK 3.0 syllabus groups Levels 7–9 as one advanced band, not three separate official vocabulary levels.
- MINAMI's HSK 7, HSK 8 and HSK 9 selectors are internal learning stages only. They must not be described as official separate word lists.
- The current syllabus includes 5,600 new vocabulary entries and 134 advanced-band grammar points.
- Each MINAMI lesson uses 25 vocabulary entries, 3–5 grammar notes, at least 2 example sentences and at least 4 practice questions.

## Sources

- Official syllabus and test service: https://www.chinesetest.cn/syllabus (2025-11 edition).
- Vocabulary and grammar reference mirror, synced from the official query system and checked against published counts: https://github.com/ofou/hsk (files `词汇.csv`, `语法.csv`).
- Vietnamese meanings: CVDICT, https://github.com/ph0ngp/CVDICT, CC BY-SA 4.0. Each new vocabulary item is matched by simplified headword and exact pinyin reading; only dictionary glosses with a matching reading are used.

## 2026-12-31 expansion

- Added one lesson to each internal stage: `zh-hsk7-04` (B), `zh-hsk8-04` (K), `zh-hsk9-04` (T).
- Adds 75 vocabulary items, each with the official syllabus pinyin and CVDICT glosses; source row IDs are recorded in `hsk7_9_provenance.json`.
- Adds 9 grammar notes drawn from official grammar rows 480–482 and 484–489. Example Chinese sentences are taken from the corresponding official grammar syllabus rows and their row IDs are recorded in provenance.
- Pinyin and Vietnamese translations of the example sentences are editorial transcriptions/translations and remain pending independent teacher review.
- All three new lessons remain `verified:false`, `needs_review:true`. No content is marked officially verified.
- Existing 9 lesson IDs, words, examples, exercises and the `minami_chinese_lessons_completed_v1` persistence key are preserved.

## Attribution and licensing

Vietnamese glosses are adapted from CVDICT by Phong Phan. The public-facing HSK lesson introductions name CVDICT and its author; the source repository and CC BY-SA 4.0 license are recorded here. Derived dictionary gloss material remains subject to the source ShareAlike terms.

- CVDICT's own README warns that its Vietnamese glosses were translated from CC-CEDICT with AI assistance and may contain errors. Therefore MINAMI keeps all derived entries `verified:false`, `needs_review:true` until an independent teacher/dictionary review is completed. The source is a reference, not a claim of authoritative Vietnamese equivalence.

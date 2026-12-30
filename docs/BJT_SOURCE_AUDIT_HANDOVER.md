# BJT source audit and handover

**Status:** audit/draft only; no production BJT asset changed.  
**Base commit:** `2e1cc4af7da8d4458623a3f1c50cffd620084833`.  
**Scope:** `assets/bjt/business_japanese_lessons.json`, `assets/bjt_practice.json`, BJT tests.

## 1. Source policy

Use separate evidence layers:

1. Official BJT pages establish the test's skills, task formats, level descriptors, and selected examples.
2. A vocabulary/grammar reference must directly support the exact lexical item, reading, meaning, usage, and example. A generic BJT homepage or exam-format page is not enough.
3. A source-backed example can be listed in the draft while remaining `verified:false` and `needs_review:true`; a draft Vietnamese translation is not an independently verified translation.
4. Do not reproduce substantial protected textbook or sample-test content. Use short evidence excerpts, original MINAMI explanations, and citations.

## 2. Official source references

| Source | What it can support | What it cannot support by itself |
|---|---|---|
| [BJT level and samples](https://www.kanken.or.jp/bjt/about/level_sample/) | Three skill areas, level descriptors, task format | All 240 vocabulary meanings or 36 grammar explanations |
| [Part 1 聴解](https://www.kanken.or.jp/bjt/about/level_sample/sample01/) | Listening task types; short evidence for 名刺, 取引先, honorific/context terms | The full vocabulary list or all grammar patterns |
| [Part 2 聴読解](https://www.kanken.or.jp/bjt/about/level_sample/sample02/) | Listening-reading task types; short evidence for 転送, クレーム, 品質, 見積書, 契約, 条件 | All terms in the curriculum |
| [Part 3 読解](https://www.kanken.or.jp/bjt/about/level_sample/sample03/) | Reading task types; short evidence for 納期 in context | A full grammar syllabus |
| [BJT study materials](https://www.kanken.or.jp/bjt/book/) | Officially recommended practice/learning books; some include levelled workplace vocabulary and example sentences | Content not publicly viewable without the book |
| [JICE Japanese for Work](https://jice.org/en/activities/integration-japanese/japanese-text.html) | Workplace communication and vocabulary/expression materials; Vietnamese sample availability | Exact contents until the samples/books are inspected |
| [3A Nihongo de Hataraku!](https://www.3anet.co.jp/np/en/books/4012/) | Workplace vocabulary, expressions, dialogues and pattern explanations | A source citation for a specific entry until the relevant page is inspected |
| [Japan Times Business Japanese revised edition](https://bookclub.japantimes.co.jp/en/book/b669142.html) | 23 business situations, vocabulary/expressions, Vietnamese translations and sample materials | Exact item evidence until the sample/index is inspected |

## 3. Curriculum audit

File: `assets/bjt/business_japanese_lessons.json`  
Blob SHA: `c1ffe65566bc3818d12988349d1a08b0f98a0752`

- 12 lessons, 240 vocabulary entries, 36 grammar notes, 36 questions.
- Each lesson has 20 words, 3 grammar notes, 4 dialogue lines, a Japanese reading and Vietnamese translation.
- Questions cover exactly 12 each of `聴解`, `聴読解`, and `読解`; all 36 have four options, a valid answer index and an explanation field. This validates structure, not semantic correctness of every answer.
- 0/240 vocabulary entries currently have a bilingual example and item-specific source.
- 0/36 grammar notes have a structured example pair and item-specific source.
- 11 short source-backed vocabulary-context examples are recorded in `bjt_source_backed_examples_draft.json`, across the relevant lessons. These remain drafts; readings and full Vietnamese lexical meanings still need dictionary/reference review.
- 229 vocabulary entries remain without direct evidence in the currently inspected public official BJT sample pages.
- Eight words repeat across lessons: 保留 (02/06), 転送 (02/04), 調整 (03/07), 至急 (04/07), 恐縮 (04/07), 期限 (04/07), 合意 (06/09), 条件 (07/09). No within-lesson duplicate was found. Do not deduplicate across lessons automatically.

## 4. Practice-bank audit

File: `assets/bjt_practice.json`  
Blob SHA: `7f11086d13594d1d758f61214b15087e3a4a82f8`

- 31 IDs, range 1–31, no duplicate IDs.
- ID 4 is a structure/reference-only record and contains no question.
- The other 30 records each have one question, four choices, one answer-key value that points to an existing option, and a Vietnamese explanation.
- All 30 actual questions are labelled under `読解部門(...)`. Current coverage is therefore 30 reading questions, 0 listening questions and 0 listening-reading questions. ID 4 is a general structure reference, not a listening or listening-reading practice item.
- There are 18 repeated generic prompt strings, but the passages differ. This is a reusable question stem, not enough evidence to call the questions duplicate. Review semantic overlap manually.
- All 31 records have `verified:false` and `needs_review:true`; 30 are `unverified_draft`, while ID 4 is `reference_linked`. All currently point to the same general BJT URL, not item-level evidence.
- Structural answer-key checks pass; answer correctness and the suitability of each distractor have not been independently validated.

## 5. Source-backed draft

See `docs/bjt_source_backed_examples_draft.json`.

- It contains all 12 lesson IDs.
- It includes only short Japanese examples explicitly visible on the cited official BJT sample pages and a clearly labelled draft Vietnamese translation.
- Each listed example remains `verified:false`, `needs_review:true`.
- No grammar item is promoted to source-backed because the inspected official pages do not directly substantiate the 36 existing grammar notes.
- This file is documentation/audit material only; it is not added to Flutter assets and does not alter user progress.

## 6. Required source approvals / access checklist

Please approve or provide access to at least one of these sources before the remaining lexical/grammar work is marked complete:

- [ ] Official BJT Official Practice Test & Guide (Kanken): inspect relevant vocabulary, grammar, audio scripts and answer explanations.
- [ ] Kanken's `それ、知りたかった！カイシャの日本語`: inspect levelled vocabulary lists and example sentences.
- [ ] JICE `Japanese for Work` Workplace Communication I–III and Vocabulary & Expression I–III: inspect Vietnamese samples and the corresponding vocabulary lists.
- [ ] Japan Times `ビジネス日本語 オール・イン・ワン［改訂版］` (2025): inspect sample, index, vocabulary and Vietnamese expression translations.
- [ ] 3A `にほんごで働く！ビジネス日本語30時間`: inspect vocabulary list and sentence-pattern explanations.
- [ ] If no paid textbook is available, approve use of reputable public Japanese dictionaries/grammar references for item-level reading/meaning/usage, plus the official BJT pages for business-context relevance.

For paid books, MINAMI needs lawful access to the actual relevant pages; publisher catalogue descriptions alone are not evidence for a specific word or grammar item.

## 7. Remaining work before BJT handover can be marked complete

1. For each of 240 words, verify spelling, kana reading, part of speech where relevant, Vietnamese meaning and one Japanese–Vietnamese example; attach a distinct source URL/page reference.
2. For all 36 grammar notes, verify form, meaning, register/usage constraints, Japanese example, Vietnamese translation and source. Correct misleading explanations before adding any example.
3. Review the eight cross-lesson repeats and explicitly label intentional spaced review versus accidental repetition; preserve all current lesson IDs and progress keys.
4. Review all 30 practice questions for semantic answer correctness, distractor plausibility, explanation quality and level alignment. Preserve IDs 1–31.
5. Create original 聴解 and 聴読解 practice with suitable audio/script or listening-media plan and accompanying evidence; do not relabel existing reading questions to simulate skill coverage.
6. Keep every unreviewed record `verified:false` / `needs_review:true`. Only an independent reviewer may change status after checking the cited evidence.
7. Run Flutter data tests, widget tests, full MINAMI CI, and regression checks. Do not claim live/device acceptance from CI alone.

## 8. Project handover status

- HSK 7–9: user-provided project handover says deployed; official textbook/source verification remains explicitly unconfirmed.
- MINAMI 3D PR #69: still open and draft; head `b06af74b601a0126bf0e3ea2ddb6169e21e42258`. Validate MINAMI Web run #401 (run ID `52567484136`) completed successfully. It is CI evidence only; backend upload/provider/notification and real-device tests are not thereby verified.
- BJT: curriculum and reading practice structure exist, but item-level source verification is incomplete. This handover records 11 sourced example drafts, 229 vocabulary entries without direct sample-page evidence, 36 grammar notes still needing source-backed examples, and missing listening/listening-reading practice in the 30-question bank.
- No HSK, dictionary, driving-license, production BJT asset, `web/index.html`, or `web/404.html` file is changed by this audit branch.

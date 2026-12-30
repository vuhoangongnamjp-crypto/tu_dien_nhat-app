# MINAMI BJT learning content sources and policy

## Official reference sources

- BJT official overview: https://www.kanken.or.jp/bjt/english/
- Official level guide and public sample question formats: https://www.kanken.or.jp/bjt/about/level_sample/
- Official study materials: https://www.kanken.or.jp/bjt/book/
- Official notice of specification changes effective 1 April 2027: https://www.kanken.or.jp/bjt/english/topics/2026/121515969.html

## What MINAMI follows

The current BJT public outline describes three parts:
1. Listening comprehension (聴解)
2. Listening and reading comprehension (聴読解)
3. Reading comprehension (読解)

The public level guide describes six levels from J5 to J1+ and a current 0–800 score scale. The official notice dated 15 December 2026 states that from 1 April 2027 the score scale changes to 100–1,000, while the purpose, measured abilities and question format remain unchanged. New score thresholds are expected around March 2027. MINAMI therefore teaches the three skill areas and avoids hard-coding future score thresholds.

## Content licensing and originality

The lesson dataset in `assets/bjt/business_japanese_lessons.json` is original MINAMI-authored learning material based on public descriptions of workplace communication competencies and common Japanese business situations. It does not reproduce official BJT sample questions, paid books, audio, illustrations, or past exam items. Public official sample pages are linked as references for learners; their protected content is not copied into MINAMI.

## Initial release scope

Twelve original lessons, each with 20 vocabulary entries, three business grammar/honorific notes, an original dialogue, a workplace reading passage with Vietnamese translation, and three original practice questions covering the listening, listening-reading, and reading skill areas. Japanese text-to-speech is used for vocabulary and dialogue pronunciation.


## User-provided reference book reviewed (historical edition)

- Source: *ビジネス日本語能力テスト 体験テストと解説* (Kiyokata Kato), revised edition; Vietnamese edition titled *Đề thi thử và đáp án kỳ thi năng lực tiếng Nhật thương mại BJT*.
- The uploaded searchable extraction contains 220 pages and approximately 110,418 characters. The copyright page identifies the Japanese copyright as 2009 and the Vietnamese translation copyright as 2016, and explicitly prohibits reproduction or distribution without permission.
- The book's introductory description and contents are useful as historical learning references for business communication, listening, listening-reading, reading, vocabulary/grammar, and test-taking strategies. Its described mock test uses 100 questions and 120 minutes with accompanying CD audio. This is an older format and must **not** be presented as the current BJT exam specification.
- Current MINAMI exam-format facts are taken from Kanken's current official pages, not inferred from the older book. The current public outline is a CBT test of 80 questions and approximately two hours, with three parts. The official 15 December 2026 notice changes the score scale on 1 April 2027 from 0–800 to 100–1,000 and changes level thresholds; it says the test purpose, measured abilities, and question format remain unchanged.
- Copyright handling: do not publish the book's questions, answer keys, scripts, passages, illustrations, audio, or substantial translations. Use it only to understand broad topic coverage and study approaches; write original MINAMI examples and practice questions. Do not mark any learning item as verified merely because it appears in this book.
- Source-quality decision: the scanned red PDF and the green PDF with very sparse extractable text were excluded from content production. The uploaded searchable 220-page extraction is retained as a reference only; pages with sparse or image-only text are not treated as fully reviewed.

## Current official references checked for this update

- Current CBT outline and question count: https://www.kanken.or.jp/bjt/english/about/feature.html
- Current official three-part sample format and level guide: https://www.kanken.or.jp/bjt/about/level_sample/
- 15 December 2026 score-scale change notice: https://www.kanken.or.jp/bjt/english/topics/2026/121515969.html


## Expanded original curriculum (18 lessons)

- Six new lessons (bjt-13 through bjt-18) were added: reading charts and business figures; quality and defect handling; project progress and risk; compliance and information security; negotiation and contract conditions; intercultural communication.
- Each new lesson contains 20 vocabulary entries with readings and Vietnamese meanings, 3 usage/grammar notes, a four-line original dialogue, a Japanese workplace reading with Vietnamese translation, and three original questions spanning 聴解・聴読解・読解.
- The six lessons are original MINAMI-authored learning scenarios. They are mapped to publicly described BJT abilities such as situational awareness, intent interpretation, appropriate response, business-document processing, language fundamentals, handling unfamiliar expressions, and intercultural adjustment. This mapping is instructional, not an official endorsement or validation of each item.
- All six lessons are explicitly `verified:false`, `needs_review:true`, and have no verification source assigned. A teacher must review the Japanese, readings, meanings, grammar, translations, answers, and explanations before any item is marked verified.
- Official reference for the competency framework: https://www.kanken.or.jp/bjt/leader/
- Official reference for the three sections and sample question types: https://www.kanken.or.jp/bjt/about/level_sample/
- The existing 12 lesson IDs and content are preserved unchanged. Existing completion IDs in `minami_bjt_lessons_completed_v1` remain valid; the curriculum expands from 12 to 18 lessons.


## Source-informed expansion (24 lessons)

- Six additional original MINAMI lessons (bjt-19 through bjt-24) were added after reviewing the user-provided searchable extraction of the historical BJT practice book.
- The extraction's introductory and strategy sections (notably the broad descriptions of the listening, listening-reading and reading parts, and the strategy chapters around extracted pages 183–192) informed only the curriculum themes: identifying speaker intent and key points; matching audio with schedules and documents; reading internal email and notices; choosing appropriate honorific expressions; inferring unfamiliar words from context; and managing time and question strategy.
- No source question, answer key, audio script, protected passage, illustration, or substantial translation was copied. All examples, dialogues, passages, vocabulary explanations and practice questions are newly authored by MINAMI.
- The scanned red PDF and sparse-text green PDF remain excluded. The searchable extraction is a historical reference only and is not used to assert current BJT test specifications.
- All six new lessons remain `verified:false`, `needs_review:true`; independent teacher review is required before any verification status changes.
- The existing 18 lesson IDs and content are preserved. The curriculum now contains 24 lessons; progress continues to use the existing `minami_bjt_lessons_completed_v1` key and retains prior completion IDs.


## Original expansion to 30 lessons (2026-12-31)

- Added six original MINAMI lessons (bjt-25 through bjt-30): customer visits, meeting facilitation/minutes, complaint handling and recurrence prevention, contracts/compliance, HR evaluation/team development, and market research/proposals.
- Each new lesson contains 20 distinct vocabulary entries, 3 grammar notes, a four-line dialogue, a Japanese reading with Vietnamese translation, and three original practice questions covering 聴解, 聴読解 and 読解.
- The scenarios and language are newly authored; no protected book questions, answer keys, audio scripts or passages were copied.
- All six lessons remain `verified:false`, `needs_review:true` pending independent teacher review.
- Existing 24 lesson IDs/content and the existing progress mechanism are preserved.

- The 120 vocabulary entries across the six new lessons are unique within this expansion. A small number of core business terms intentionally recur from earlier lessons for contextual review and reinforcement.

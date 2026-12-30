# MINAMI Chinese HSK 7–9 data sources

## Official scope

The November 2025 HSK 3.0 examination syllabus groups Levels 7–9 as one combined advanced band: 5,600 new vocabulary entries and 134 advanced-band grammar rows. MINAMI's HSK 7, HSK 8 and HSK 9 selectors are internal study stages only; they are not three official vocabulary lists.

Official syllabus entry point: https://www.chinesetest.cn/syllabus

## Vocabulary and pinyin

- Source syllabus: HSK 3.0, November 2025 edition.
- Traceable transcription: [hsk-3.0-vocabulary-dataset](https://github.com/uranbekanarbaev/hsk-3.0-vocabulary-dataset/tree/6859875bf3ba3b7209dee3b23171f893f7493776), pinned commit `6859875bf3ba3b7209dee3b23171f893f7493776`, file `data/by-level/hsk-7-9.json`.
- The source ID, simplified Hanzi, pinyin, homograph metadata and source PDF page are recorded in `hsk7_9_provenance.json`.
- Source IDs are retained so homographs and different readings are not collapsed into one entry.

## Vietnamese meanings

- Source: [CVDICT](https://github.com/ph0ngp/CVDICT), by Phong Phan, pinned commit `c379d909e308343a247e51619f7839a2060a271c`.
- License: [Creative Commons Attribution-ShareAlike 4.0 International](https://creativecommons.org/licenses/by-sa/4.0/).
- Meanings are matched by simplified Hanzi and exact pinyin reading. Up to three clean glosses are retained; Chinese cross-reference, variant and measure-word fragments are excluded.
- CVDICT attribution and ShareAlike terms apply to derived Vietnamese gloss data.
- CVDICT's README warns that many translations were produced with AI assistance and may contain errors. Its glosses are references, not independently verified Vietnamese definitions.

## Grammar and source examples

- Source: [ofou/hsk](https://github.com/ofou/hsk), pinned commit `14d4612ed99766f1385bd49730aabf8a96dc145f`, file `语法.csv`.
- The mirror identifies the Chinese Tests Service HSK 3.0 query system as its upstream source: https://www.chinesetest.cn/syllabus.
- Advanced grammar rows and exact Chinese example sentences are recorded by source row in `hsk7_9_provenance.json`.
- Vietnamese grammar explanations, example pinyin and example translations are not fabricated; they remain pending teacher review. Example pinyin and Vietnamese translations are intentionally left blank when the source does not provide them.

## MINAMI expansion · 2026-12-31

- 60 lessons total: 20 internal lessons in each MINAMI stage (7, 8 and 9).
- 25 vocabulary entries per lesson: 500 entries per internal stage and 1,500 entries overall.
- 48 lessons / 1,200 vocabulary entries added; the previous 12 lessons and their IDs are preserved.
- This first version covers 1,500 of the 5,600 new advanced-band entries (about 26.8%). It is not the complete HSK 7–9 vocabulary curriculum.
- Each new lesson contains three grammar patterns selected from the 134 official advanced-band grammar rows, two source example sentences, on-device text-to-speech playback, a short sourced reading section and at least five exercises.
- A 10-question cumulative review is appended after lessons 05, 10, 15 and 20 in each internal stage (12 checkpoints total).
- All HSK 7–9 content remains `verified:false`, `needs_review:true` until an independent teacher/editor review is completed.

## Attribution and rights

Vietnamese glosses are adapted from CVDICT by Phong Phan, CC BY-SA 4.0. Include attribution and link to the source when redistributing those derived glosses.

The HSK syllabus and its vocabulary/grammar content remain subject to their original rights holders. The transcription repository's software licence does not grant a new licence to the underlying official syllabus content. The ofou/hsk repository's MIT licence covers its code, not the upstream official syllabus data.

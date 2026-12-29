import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:tu_dien_nhat/services/dictionary_search_index.dart';
import 'package:tu_dien_nhat/services/japanese_search_ranker.dart';

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr.writeln('Usage: dart run tool/benchmark_dictionary_search_index.dart <final.csv>');
    exitCode = 64;
    return;
  }

  var bytes = await File(args.single).readAsBytes();
  final byteCount = bytes.length;
  var csv = utf8.decode(bytes, allowMalformed: true);

  final parseWatch = Stopwatch()..start();
  var parseYieldEvents = 0;
  var parseTimerTicks = 0;
  final parseTimer = Timer.periodic(
    const Duration(milliseconds: 1),
    (_) => parseTimerTicks++,
  );
  late final List<DictionaryEntry> entries;
  try {
    entries = await parseCommonDictionaryCsvAsync(
      csv,
      kanaToRomaji: JapaneseSearchRanker.kanaToRomaji,
      onProgress: (progress) {
        if (progress < 1) parseYieldEvents++;
      },
    );
  } finally {
    parseWatch.stop();
    parseTimer.cancel();
  }
  if (parseYieldEvents == 0 || parseTimerTicks == 0) {
    throw StateError(
      'CSV parsing did not yield to the event loop (yield events: ' +
      parseYieldEvents.toString() + ', timer ticks: ' +
      parseTimerTicks.toString() + ').',
    );
  }

  stdout.writeln('CSV bytes: ' + byteCount.toString());
  stdout.writeln('CSV records: ' + entries.length.toString());

  // Release raw bytes/text before allocating the index.
  csv = '';
  bytes = Uint8List(0);

  if (entries.length != 360083) {
    throw StateError(
      'Expected 360,083 CSV records, found ' + entries.length.toString() + '.',
    );
  }
  if (entries.first.word != '〇') {
    throw StateError(
      'Unexpected first CSV record: ' + entries.first.word +
      '. The parser may have dropped or misread the first row.',
    );
  }

  final probe = entries.firstWhere(
    (entry) => normalizeDictionarySearch(entry.word).isNotEmpty,
  );

  var timerTicks = 0;
  var indexYieldEvents = 0;
  final timer = Timer.periodic(
    const Duration(milliseconds: 1),
    (_) => timerTicks++,
  );
  final indexWatch = Stopwatch()..start();
  late final DictionaryIndex index;
  try {
    index = await DictionaryIndex.buildAsync(
      entries,
      kanaToRomaji: JapaneseSearchRanker.kanaToRomaji,
      onProgress: (progress) {
        if (progress < 1) indexYieldEvents++;
      },
    );
  } finally {
    indexWatch.stop();
    timer.cancel();
  }

  if (indexYieldEvents == 0 || timerTicks == 0) {
    throw StateError(
      'Index build did not yield to the event loop (yield events: ' +
      indexYieldEvents.toString() + ', timer ticks: ' +
      timerTicks.toString() + ').',
    );
  }

  final searchResults = await index.searchAsync(probe.word, limit: 1);
  final normalizedProbe = normalizeDictionarySearch(probe.word);
  if (searchResults.isEmpty ||
      normalizeDictionarySearch(searchResults.first.entry.word) != normalizedProbe) {
    throw StateError('Exact two-character-bucket probe failed for ' + probe.word + '.');
  }

  stdout.writeln('CSV parse ms: ' + parseWatch.elapsedMilliseconds.toString());
  stdout.writeln('CSV parse yield events: ' + parseYieldEvents.toString());
  stdout.writeln('1ms event-loop timer ticks during parse: ' + parseTimerTicks.toString());
  stdout.writeln('Index build ms: ' + indexWatch.elapsedMilliseconds.toString());
  stdout.writeln('Index yield events: ' + indexYieldEvents.toString());
  stdout.writeln('1ms event-loop timer ticks during build: ' + timerTicks.toString());
  stdout.writeln('Exact bucket probe: ' + probe.word +
      ' (' + searchResults.length.toString() + ' result)');
}

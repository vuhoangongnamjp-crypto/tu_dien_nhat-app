/// Converts CC-CEDICT numbered Pinyin (for example, "ni3 hao3")
/// into learner-friendly tone marks ("nǐ hǎo").
///
/// Neutral tone 5 remains unmarked. Tokens without a trailing tone number,
/// including numeric prefixes such as "3D", are preserved.
String formatChinesePinyin(String input) {
  const toneMarks = <String, List<String>>{
    'a': ['ā', 'á', 'ǎ', 'à'],
    'e': ['ē', 'é', 'ě', 'è'],
    'i': ['ī', 'í', 'ǐ', 'ì'],
    'o': ['ō', 'ó', 'ǒ', 'ò'],
    'u': ['ū', 'ú', 'ǔ', 'ù'],
    'ü': ['ǖ', 'ǘ', 'ǚ', 'ǜ'],
  };

  final parts = RegExp(r'\S+|\s+').allMatches(input).map((m) => m.group(0)!);
  return parts.map((part) {
    final match = RegExp(r'^([A-Za-züÜ:]+)([1-5])$').firstMatch(part);
    if (match == null) return part;

    final syllable = match.group(1)!.replaceAll('u:', 'ü');
    final tone = int.parse(match.group(2)!);
    if (tone == 5) return syllable;

    final lower = syllable.toLowerCase();
    var vowelIndex = lower.indexOf('a');
    if (vowelIndex < 0) vowelIndex = lower.indexOf('e');
    if (vowelIndex < 0) {
      final ouIndex = lower.indexOf('ou');
      if (ouIndex >= 0) {
        vowelIndex = ouIndex;
      } else {
        for (var i = lower.length - 1; i >= 0; i--) {
          if ('aeiouü'.contains(lower[i])) {
            vowelIndex = i;
            break;
          }
        }
      }
    }
    if (vowelIndex < 0) return syllable;

    final originalVowel = syllable[vowelIndex];
    final marks = toneMarks[originalVowel.toLowerCase()];
    if (marks == null) return syllable;
    var marked = marks[tone - 1];
    if (originalVowel.toUpperCase() == originalVowel) {
      marked = marked.toUpperCase();
    }
    return syllable.replaceRange(vowelIndex, vowelIndex + 1, marked);
  }).join();
}

import 'dart:math';

/// Text normalisation and forgiving answer matching for young learners.
/// Accent-independent: compares recognised words, never "accent quality".
class TextMatch {
  static const _numbers = {
    '0': 'zero', '1': 'one', '2': 'two', '3': 'three', '4': 'four', '5': 'five', '6': 'six',
    '7': 'seven', '8': 'eight', '9': 'nine', '10': 'ten', '11': 'eleven', '12': 'twelve',
    '20': 'twenty', '50': 'fifty', '100': 'hundred',
  };

  static String normalize(String s) {
    var t = s.toLowerCase().replaceAll('’', "'").replaceAll(RegExp(r"[^a-z0-9' ]+"), ' ');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.split(' ').map((w) => _numbers[w] ?? w).join(' ');
  }

  static List<String> tokens(String s) {
    final n = normalize(s);
    return n.isEmpty ? [] : n.split(' ');
  }

  static int levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        cur[j] = min(min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  /// Similar words: allows one small slip for words of 4+ letters (speech recogniser noise).
  static bool similarWord(String a, String b) {
    if (a == b) return true;
    if (a.length < 4 || b.length < 4) return false;
    return levenshtein(a, b) <= (max(a.length, b.length) >= 7 ? 2 : 1);
  }

  /// True if [answer] contains [target] (word or phrase) allowing small slips.
  static bool containsPhrase(String answer, String target) {
    final a = tokens(answer);
    final t = tokens(target);
    if (t.isEmpty) return false;
    for (var i = 0; i + t.length <= a.length; i++) {
      var ok = true;
      for (var j = 0; j < t.length; j++) {
        if (!similarWord(a[i + j], t[j])) {
          ok = false;
          break;
        }
      }
      if (ok) return true;
    }
    return false;
  }

  static bool matchesAny(String answer, Iterable<String> accepted) =>
      accepted.any((t) => containsPhrase(answer, t));

  /// Every group must match at least one keyword.
  static bool matchesGroups(String answer, List<List<String>> groups) =>
      groups.every((g) => matchesAny(answer, g));

  /// Exact sentence comparison ignoring case and punctuation.
  static bool sameSentence(String a, String b) => normalize(a) == normalize(b);

  /// Finds the first word the child got different from the model sentence, for gentle correction.
  static String? firstDifference(String said, String model) {
    final s = tokens(said), m = tokens(model);
    final al = ReadingAligner.align(m, s);
    for (final w in al) {
      if (w.status != WordStatus.correct) return w.word;
    }
    return null;
  }
}

enum WordStatus { correct, missed, substituted }

class AlignedWord {
  final String word;
  final WordStatus status;
  final String? heard;
  const AlignedWord(this.word, this.status, [this.heard]);
}

class ReadingResult {
  final List<AlignedWord> words;
  final int extraWords;
  const ReadingResult(this.words, this.extraWords);
  int get correct => words.where((w) => w.status == WordStatus.correct).length;
  double get accuracy => words.isEmpty ? 0 : correct / words.length;
}

/// Aligns recognised speech with the expected text (word-level edit distance).
/// This measures how many words were recognised, not pronunciation quality.
class ReadingAligner {
  static List<AlignedWord> align(List<String> expected, List<String> heard) {
    final n = expected.length, m = heard.length;
    final d = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
    for (var i = 0; i <= n; i++) {
      d[i][0] = i;
    }
    for (var j = 0; j <= m; j++) {
      d[0][j] = j;
    }
    for (var i = 1; i <= n; i++) {
      for (var j = 1; j <= m; j++) {
        final cost = TextMatch.similarWord(expected[i - 1], heard[j - 1]) ? 0 : 1;
        d[i][j] = min(min(d[i - 1][j] + 1, d[i][j - 1] + 1), d[i - 1][j - 1] + cost);
      }
    }
    final out = <AlignedWord>[];
    var i = n, j = m;
    while (i > 0) {
      if (j > 0 && d[i][j] == d[i - 1][j - 1] + (TextMatch.similarWord(expected[i - 1], heard[j - 1]) ? 0 : 1)) {
        final ok = TextMatch.similarWord(expected[i - 1], heard[j - 1]);
        out.add(AlignedWord(expected[i - 1], ok ? WordStatus.correct : WordStatus.substituted, heard[j - 1]));
        i--;
        j--;
      } else if (j > 0 && d[i][j] == d[i][j - 1] + 1) {
        j--;
      } else {
        out.add(AlignedWord(expected[i - 1], WordStatus.missed));
        i--;
      }
    }
    return out.reversed.toList();
  }

  static ReadingResult assess(String expectedText, String heardText) {
    final e = TextMatch.tokens(expectedText);
    final h = TextMatch.tokens(heardText);
    final words = align(e, h);
    final matched = words.where((w) => w.status != WordStatus.missed).length;
    return ReadingResult(words, max(0, h.length - matched));
  }
}

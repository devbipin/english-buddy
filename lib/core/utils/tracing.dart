import 'dart:math';
import 'dart:ui';

/// Letter stroke templates in a unit box (0..1). Strokes are listed in the guided order.
class LetterTemplates {
  static List<Offset> _line(double x1, double y1, double x2, double y2, [int n = 14]) =>
      List.generate(n + 1, (i) => Offset(x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n));

  /// Arc from [a1] to [a2] degrees (0 = right, 90 = down) around (cx, cy).
  static List<Offset> _arc(double cx, double cy, double rx, double ry, double a1, double a2, [int n = 24]) =>
      List.generate(n + 1, (i) {
        final a = (a1 + (a2 - a1) * i / n) * pi / 180;
        return Offset(cx + rx * cos(a), cy + ry * sin(a));
      });

  // x-height for lowercase is 0.45..1.0, ascender top 0.1.
  static final Map<String, List<List<Offset>>> _t = {
    'A': [_line(.5, .1, .15, 1), _line(.5, .1, .85, 1), _line(.28, .65, .72, .65)],
    'B': [_line(.2, .1, .2, 1), [..._line(.2, .1, .55, .1, 4), ..._arc(.55, .3, .25, .2, -90, 90), ..._line(.55, .5, .2, .5, 4)], [..._line(.2, .5, .6, .5, 4), ..._arc(.6, .75, .27, .25, -90, 90), ..._line(.6, 1, .2, 1, 4)]],
    'C': [_arc(.55, .55, .38, .45, -40, -320)],
    'D': [_line(.2, .1, .2, 1), [..._line(.2, .1, .45, .1, 4), ..._arc(.45, .55, .38, .45, -90, 90), ..._line(.45, 1, .2, 1, 4)]],
    'E': [_line(.25, .1, .25, 1), _line(.25, .1, .8, .1), _line(.25, .55, .7, .55), _line(.25, 1, .8, 1)],
    'F': [_line(.25, .1, .25, 1), _line(.25, .1, .8, .1), _line(.25, .55, .7, .55)],
    'G': [[..._arc(.55, .55, .38, .45, -40, -360), ..._line(.93, .55, .93, .9, 6)], _line(.6, .6, .93, .6)],
    'H': [_line(.2, .1, .2, 1), _line(.8, .1, .8, 1), _line(.2, .55, .8, .55)],
    'I': [_line(.5, .1, .5, 1), _line(.3, .1, .7, .1), _line(.3, 1, .7, 1)],
    'J': [[..._line(.65, .1, .65, .75), ..._arc(.45, .75, .2, .25, 0, 180)], _line(.4, .1, .85, .1)],
    'K': [_line(.2, .1, .2, 1), _line(.8, .1, .2, .6), _line(.4, .45, .82, 1)],
    'L': [_line(.25, .1, .25, 1), _line(.25, 1, .8, 1)],
    'M': [_line(.12, 1, .12, .1), _line(.12, .1, .5, .7), _line(.5, .7, .88, .1), _line(.88, .1, .88, 1)],
    'N': [_line(.2, 1, .2, .1), _line(.2, .1, .8, 1), _line(.8, 1, .8, .1)],
    'O': [_arc(.5, .55, .38, .45, -90, 270, 36)],
    'P': [_line(.22, .1, .22, 1), [..._line(.22, .1, .55, .1, 4), ..._arc(.55, .32, .25, .22, -90, 90), ..._line(.55, .54, .22, .54, 4)]],
    'Q': [_arc(.5, .55, .38, .45, -90, 270, 36), _line(.6, .8, .9, 1.05)],
    'R': [_line(.22, .1, .22, 1), [..._line(.22, .1, .55, .1, 4), ..._arc(.55, .32, .25, .22, -90, 90), ..._line(.55, .54, .22, .54, 4)], _line(.45, .54, .82, 1)],
    'S': [[..._arc(.5, .32, .3, .22, -20, -270), ..._arc(.5, .77, .3, .23, -90, 160)]],
    'T': [_line(.12, .1, .88, .1), _line(.5, .1, .5, 1)],
    'U': [[..._line(.2, .1, .2, .7), ..._arc(.5, .7, .3, .3, 180, 0), ..._line(.8, .7, .8, .1)]],
    'V': [_line(.12, .1, .5, 1), _line(.5, 1, .88, .1)],
    'W': [_line(.05, .1, .27, 1), _line(.27, 1, .5, .4), _line(.5, .4, .73, 1), _line(.73, 1, .95, .1)],
    'X': [_line(.15, .1, .85, 1), _line(.85, .1, .15, 1)],
    'Y': [_line(.15, .1, .5, .55), _line(.85, .1, .5, .55), _line(.5, .55, .5, 1)],
    'Z': [_line(.15, .1, .85, .1), _line(.85, .1, .15, 1), _line(.15, 1, .85, 1)],
    'a': [_arc(.48, .73, .27, .27, -30, -360), _line(.75, .45, .75, 1)],
    'b': [_line(.25, .1, .25, 1), _arc(.5, .73, .25, .27, 180, -180)],
    'c': [_arc(.52, .73, .3, .27, -40, -320)],
    'd': [_arc(.5, .73, .25, .27, 0, 360), _line(.75, .1, .75, 1)],
    'e': [[..._line(.22, .73, .78, .73, 8), ..._arc(.5, .73, .28, .27, 0, -320)]],
    'f': [[..._arc(.62, .25, .17, .15, -10, -180), ..._line(.45, .25, .45, 1)], _line(.25, .48, .7, .48)],
    'g': [_arc(.48, .7, .26, .25, 0, 360), [..._line(.74, .45, .74, 1.1), ..._arc(.5, 1.1, .24, .18, 0, 160)]],
    'h': [_line(.25, .1, .25, 1), [..._arc(.5, .7, .25, .25, 180, 360), ..._line(.75, .7, .75, 1)]],
    'i': [_line(.5, .45, .5, 1), _line(.5, .25, .5, .29, 2)],
    'j': [[..._line(.58, .45, .58, 1.05), ..._arc(.4, 1.05, .18, .15, 0, 160)], _line(.58, .25, .58, .29, 2)],
    'k': [_line(.25, .1, .25, 1), _line(.72, .45, .25, .78), _line(.4, .68, .75, 1)],
    'l': [_line(.5, .1, .5, 1)],
    'm': [_line(.12, .45, .12, 1), [..._arc(.31, .65, .19, .2, 180, 360), ..._line(.5, .65, .5, 1)], [..._arc(.69, .65, .19, .2, 180, 360), ..._line(.88, .65, .88, 1)]],
    'n': [_line(.25, .45, .25, 1), [..._arc(.5, .7, .25, .25, 180, 360), ..._line(.75, .7, .75, 1)]],
    'o': [_arc(.5, .73, .28, .27, -90, 270, 30)],
    'p': [_line(.25, .45, .25, 1.25), _arc(.5, .73, .25, .27, 180, -180)],
    'q': [_arc(.5, .73, .25, .27, 0, 360), _line(.75, .45, .75, 1.25)],
    'r': [_line(.3, .45, .3, 1), _arc(.55, .68, .25, .22, 180, 300)],
    's': [[..._arc(.5, .58, .22, .13, -20, -270), ..._arc(.5, .86, .22, .14, -90, 160)]],
    't': [_line(.45, .2, .45, 1), _line(.22, .45, .72, .45)],
    'u': [[..._line(.25, .45, .25, .75), ..._arc(.5, .75, .25, .25, 180, 0)], _line(.75, .45, .75, 1)],
    'v': [_line(.2, .45, .5, 1), _line(.5, 1, .8, .45)],
    'w': [_line(.08, .45, .28, 1), _line(.28, 1, .5, .6), _line(.5, .6, .72, 1), _line(.72, 1, .92, .45)],
    'x': [_line(.22, .45, .78, 1), _line(.78, .45, .22, 1)],
    'y': [_line(.2, .45, .5, .9), _line(.8, .45, .35, 1.25)],
    'z': [_line(.22, .45, .78, .45), _line(.78, .45, .22, 1), _line(.22, 1, .78, 1)],
  };

  static bool has(String ch) => _t.containsKey(ch);
  static List<List<Offset>> of(String ch) => _t[ch] ?? const [];
}

class TraceResult {
  final double coverage; // share of the letter shape the child traced
  final double precision; // share of the child's ink that stayed near the letter
  final List<Offset> missedPoints; // template points not covered (shown as hints)
  const TraceResult(this.coverage, this.precision, this.missedPoints);
  bool get passed => coverage >= 0.7 && precision >= 0.6;
  int get stars => !passed ? 0 : (coverage >= 0.9 && precision >= 0.8 ? 3 : (coverage >= 0.8 ? 2 : 1));
}

/// Tolerant tracing evaluation: shape coverage + staying on the path. No perfect handwriting needed.
class TracingEvaluator {
  static TraceResult evaluate(List<List<Offset>> template, List<List<Offset>> userStrokes, {double tolerance = 0.12}) {
    final tpl = template.expand((s) => s).toList();
    final ink = userStrokes.expand((s) => s).toList();
    if (tpl.isEmpty || ink.isEmpty) return TraceResult(0, 0, tpl);
    bool near(Offset p, List<Offset> pts) => pts.any((q) => (p - q).distance <= tolerance);
    final missed = tpl.where((p) => !near(p, ink)).toList();
    final coverage = 1 - missed.length / tpl.length;
    final densified = <Offset>[];
    for (final s in template) {
      for (var i = 0; i < s.length; i++) {
        densified.add(s[i]);
        if (i + 1 < s.length) densified.add(Offset.lerp(s[i], s[i + 1], .5)!);
      }
    }
    final onPath = ink.where((p) => near(p, densified)).length;
    return TraceResult(coverage, onPath / ink.length, missed);
  }
}

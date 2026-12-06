import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/tracing.dart';

enum PenTool { pencil, eraser }

/// Touch canvas for tracing a letter or word. Strokes are stored in unit coordinates of each letter box.
class TracingCanvas extends StatefulWidget {
  final String text; // one or more letters
  final TracingController controller;
  final bool showGuide;
  const TracingCanvas({super.key, required this.text, required this.controller, this.showGuide = true});
  @override
  State<TracingCanvas> createState() => _TracingCanvasState();
}

class TracingController extends ChangeNotifier {
  final List<List<Offset>> strokes = []; // canvas coordinates
  final List<List<List<Offset>>> _undo = [];
  PenTool tool = PenTool.pencil;
  int hintStroke = -1; // highlighted guide stroke
  List<Offset> missed = const [];
  Size size = Size.zero;

  void begin(Offset p) {
    _undo.add(strokes.map((s) => List.of(s)).toList());
    if (tool == PenTool.pencil) {
      strokes.add([p]);
    } else {
      _erase(p);
    }
    notifyListeners();
  }

  void extend(Offset p) {
    if (tool == PenTool.pencil) {
      if (strokes.isNotEmpty) strokes.last.add(p);
    } else {
      _erase(p);
    }
    notifyListeners();
  }

  void _erase(Offset p) => strokes.removeWhere((s) => s.any((q) => (q - p).distance < 22));

  void undo() {
    if (_undo.isNotEmpty) {
      strokes
        ..clear()
        ..addAll(_undo.removeLast());
      missed = const [];
      notifyListeners();
    }
  }

  void clear() {
    if (strokes.isNotEmpty) _undo.add(strokes.map((s) => List.of(s)).toList());
    strokes.clear();
    missed = const [];
    hintStroke = -1;
    notifyListeners();
  }

  void setTool(PenTool t) {
    tool = t;
    notifyListeners();
  }

  void showHint(int stroke) {
    hintStroke = stroke;
    notifyListeners();
  }

  void showMissed(List<Offset> m) {
    missed = m;
    notifyListeners();
  }
}

/// Layout helper: each letter gets a box; returns (box rect) for letter i.
class LetterLayout {
  final String text;
  final Size size;
  LetterLayout(this.text, this.size);
  int get n => max(1, text.length);
  double get box => min(size.width / n, size.height * 0.75);
  Rect rectFor(int i) {
    final totalW = box * n;
    final left = (size.width - totalW) / 2 + i * box;
    final top = (size.height - box) / 2 - box * 0.08;
    return Rect.fromLTWH(left + box * 0.08, top, box * 0.84, box * 0.84);
  }

  Offset toCanvas(int i, Offset unit) {
    final r = rectFor(i);
    return Offset(r.left + unit.dx * r.width, r.top + unit.dy * r.height);
  }

  Offset toUnit(int i, Offset p) {
    final r = rectFor(i);
    return Offset((p.dx - r.left) / r.width, (p.dy - r.top) / r.height);
  }

  /// Template strokes across all letters, in canvas coordinates.
  List<List<Offset>> templateCanvas() {
    final out = <List<Offset>>[];
    for (var i = 0; i < text.length; i++) {
      for (final s in LetterTemplates.of(text[i])) {
        out.add(s.map((u) => toCanvas(i, u)).toList());
      }
    }
    return out;
  }
}

class _TracingCanvasState extends State<TracingCanvas> {
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        widget.controller.size = size;
        return Semantics(
          label: 'Tracing area for ${widget.text.split('').join(' ')}. Draw with your finger.',
          child: GestureDetector(
            onPanStart: (d) => widget.controller.begin(d.localPosition),
            onPanUpdate: (d) => widget.controller.extend(d.localPosition),
            child: AnimatedBuilder(
              animation: widget.controller,
              builder: (_, _) => CustomPaint(size: size, painter: _TracePainter(widget.text, widget.controller, widget.showGuide)),
            ),
          ),
        );
      });
}

class _TracePainter extends CustomPainter {
  final String text;
  final TracingController c;
  final bool guide;
  _TracePainter(this.text, this.c, this.guide);

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = Colors.white;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)), bg);
    final layout = LetterLayout(text, size);
    // Writing lines
    final line = Paint()
      ..color = AppColors.sky
      ..strokeWidth = 2;
    final r0 = layout.rectFor(0);
    for (final y in [r0.top + r0.height * 0.1, r0.top + r0.height * 0.45, r0.top + r0.height]) {
      canvas.drawLine(Offset(12, y), Offset(size.width - 12, y), line);
    }
    if (guide) {
      final strokes = layout.templateCanvas();
      final dot = Paint()..color = AppColors.lavender;
      final hint = Paint()
        ..color = AppColors.gold
        ..strokeWidth = layout.box * 0.06
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (var si = 0; si < strokes.length; si++) {
        final s = strokes[si];
        for (var k = 0; k + 1 < s.length; k++) {
          final a = s[k], b = s[k + 1];
          final len = (b - a).distance;
          final steps = max(1, (len / 9).floor());
          for (var t = 0; t <= steps; t++) {
            canvas.drawCircle(Offset.lerp(a, b, t / steps)!, layout.box * 0.025, dot);
          }
        }
        if (si == c.hintStroke) {
          final path = Path()..moveTo(s.first.dx, s.first.dy);
          for (final p in s.skip(1)) {
            path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path, hint);
        }
        // numbered start dot (stroke order)
        canvas.drawCircle(s.first, layout.box * 0.05, Paint()..color = AppColors.green);
        final tp = TextPainter(
          text: TextSpan(text: '${si + 1}', style: TextStyle(color: Colors.white, fontSize: layout.box * 0.06, fontWeight: FontWeight.w800)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, s.first - Offset(tp.width / 2, tp.height / 2));
      }
    }
    final ink = Paint()
      ..color = AppColors.purple
      ..strokeWidth = max(8, layout.box * 0.055)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in c.strokes) {
      if (s.length == 1) {
        canvas.drawCircle(s.first, ink.strokeWidth / 2, Paint()..color = ink.color);
        continue;
      }
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final p in s.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, ink);
    }
    final miss = Paint()..color = AppColors.orange.withValues(alpha: 0.8);
    for (final m in c.missed) {
      canvas.drawCircle(m, layout.box * 0.03, miss);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Evaluates the controller's ink against the letters' templates (per letter, tolerant).
TraceResult evaluateTrace(String text, TracingController c) {
  final layout = LetterLayout(text, c.size);
  double cov = 0, prec = 0;
  final missed = <Offset>[];
  var counted = 0;
  for (var i = 0; i < text.length; i++) {
    final tpl = LetterTemplates.of(text[i]);
    if (tpl.isEmpty) continue;
    final r = layout.rectFor(i).inflate(layout.box * 0.12);
    final ink = c.strokes.map((s) => s.where(r.contains).map((p) => layout.toUnit(i, p)).toList()).where((s) => s.isNotEmpty).toList();
    final res = TracingEvaluator.evaluate(tpl, ink);
    cov += res.coverage;
    prec += res.precision;
    missed.addAll(res.missedPoints.map((u) => layout.toCanvas(i, u)));
    counted++;
  }
  if (counted == 0) return const TraceResult(0, 0, []);
  return TraceResult(cov / counted, prec / counted, missed);
}

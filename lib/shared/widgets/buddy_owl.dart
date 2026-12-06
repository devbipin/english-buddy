import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

enum BuddyMood { idle, speaking, listening, thinking, celebrating, encouraging }

/// Buddy the owl — an original character drawn in code (no image assets needed).
/// Soft lavender feathers, round spectacles, a teacher's bow tie and animated moods.
class BuddyOwl extends StatefulWidget {
  final BuddyMood mood;
  final double size;
  const BuddyOwl({super.key, this.mood = BuddyMood.idle, this.size = 140});

  @override
  State<BuddyOwl> createState() => _BuddyOwlState();
}

class _BuddyOwlState extends State<BuddyOwl> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String get _label => switch (widget.mood) {
        BuddyMood.idle => 'Buddy the owl is smiling',
        BuddyMood.speaking => 'Buddy is speaking',
        BuddyMood.listening => 'Buddy is listening',
        BuddyMood.thinking => 'Buddy is thinking',
        BuddyMood.celebrating => 'Buddy is celebrating',
        BuddyMood.encouraging => 'Buddy is cheering you on',
      };

  @override
  Widget build(BuildContext context) {
    final disable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      label: _label,
      image: true,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            size: Size.square(widget.size),
            painter: BuddyPainter(widget.mood, disable ? 0 : _c.value),
          ),
        ),
      ),
    );
  }
}

class BuddyPainter extends CustomPainter {
  final BuddyMood mood;
  final double t; // 0..1 loop
  BuddyPainter(this.mood, this.t);

  static const body = Color(0xFFB9A6EE);
  static const bodyDark = Color(0xFF8E76D8);
  static const belly = Color(0xFFF4EEFF);
  static const beak = Color(0xFFFFB066);
  static const tie = Color(0xFFFF7FA8);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 200;
    canvas.save();
    canvas.scale(s);
    final phase = t * 2 * pi;
    double bob = 0, tilt = 0, wing = 0;
    switch (mood) {
      case BuddyMood.idle:
        bob = sin(phase) * 2;
      case BuddyMood.speaking:
        bob = sin(phase * 2) * 2;
      case BuddyMood.listening:
        tilt = 0.12;
        bob = sin(phase) * 1;
      case BuddyMood.thinking:
        tilt = -0.1 + sin(phase) * 0.04;
      case BuddyMood.celebrating:
        bob = -((sin(phase * 2)).abs()) * 12;
        wing = 0.9 + sin(phase * 4) * 0.25;
      case BuddyMood.encouraging:
        wing = 0.5 + sin(phase * 2) * 0.2;
        bob = sin(phase * 2) * 2;
    }
    // Shadow
    canvas.drawOval(Rect.fromCenter(center: const Offset(100, 192), width: 110 + bob, height: 12),
        Paint()..color = Colors.black.withValues(alpha: 0.08));
    canvas.translate(0, bob);
    canvas.translate(100, 110);
    canvas.rotate(tilt);
    canvas.translate(-100, -110);

    final p = Paint()..isAntiAlias = true;
    // Feet
    p.color = beak;
    for (final x in [80.0, 120.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 183), width: 26, height: 12), p);
    }
    // Wings (behind body)
    p.color = bodyDark;
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(100 + side * 58, 118);
      canvas.rotate(side * (-0.25 - wing));
      canvas.drawOval(Rect.fromCenter(center: Offset(side * 6, 22), width: 34, height: 64), p);
      canvas.restore();
    }
    // Body with gradient
    final bodyRect = Rect.fromCenter(center: const Offset(100, 115), width: 130, height: 150);
    p.shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFC8B8F4), body])
        .createShader(bodyRect);
    canvas.drawOval(bodyRect, p);
    p.shader = null;
    // Ear tufts
    p.color = body;
    for (final side in [-1.0, 1.0]) {
      final path = Path()
        ..moveTo(100 + side * 30, 50)
        ..quadraticBezierTo(100 + side * 58, 18, 100 + side * 60, 30)
        ..quadraticBezierTo(100 + side * 58, 52, 100 + side * 48, 62)
        ..close();
      canvas.drawPath(path, p);
    }
    // Belly with feather scallops
    p.color = belly;
    canvas.drawOval(Rect.fromCenter(center: const Offset(100, 140), width: 82, height: 88), p);
    final scallop = Paint()
      ..color = const Color(0xFFDCD2F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (var row = 0; row < 3; row++) {
      for (var i = -1; i <= 1; i++) {
        final cx = 100.0 + i * 16 + (row.isOdd ? 8 : 0);
        if (row.isOdd && i == 1) continue;
        canvas.drawArc(Rect.fromCenter(center: Offset(cx, 130 + row * 16.0), width: 14, height: 10), 0.2, pi - 0.4, false, scallop);
      }
    }
    // Eyes (large, expressive)
    final blink = mood == BuddyMood.idle && (t > 0.92 && t < 0.97);
    for (final side in [-1.0, 1.0]) {
      final c = Offset(100 + side * 26, 82);
      p.color = Colors.white;
      canvas.drawCircle(c, 21, p);
      if (blink || mood == BuddyMood.celebrating) {
        final lid = Paint()
          ..color = AppColors.text
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(Rect.fromCenter(center: c.translate(0, 4), width: 22, height: 16), pi + 0.2, pi - 0.4, false, lid);
      } else {
        final look = switch (mood) {
          BuddyMood.thinking => const Offset(4, -5),
          BuddyMood.listening => Offset(side * 2, 2),
          _ => Offset(sin(phase) * 1.5, 1),
        };
        p.color = AppColors.text;
        canvas.drawCircle(c + look, 11, p);
        p.color = Colors.white;
        canvas.drawCircle(c + look + const Offset(-4, -4), 4, p);
        canvas.drawCircle(c + look + const Offset(3, 3), 1.8, p);
      }
    }
    // Round spectacles
    final glasses = Paint()
      ..color = const Color(0xFF4B3F72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    for (final side in [-1.0, 1.0]) {
      canvas.drawCircle(Offset(100 + side * 26, 82), 24, glasses);
    }
    canvas.drawArc(Rect.fromCenter(center: const Offset(100, 80), width: 10, height: 8), pi, pi, false, glasses);
    // Rosy cheeks
    p.color = const Color(0xFFFFB3C7).withValues(alpha: 0.7);
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(100 + side * 44, 104), width: 16, height: 9), p);
    }
    // Beak (opens while speaking)
    final open = mood == BuddyMood.speaking ? (sin(phase * 6).abs() * 7) : (mood == BuddyMood.celebrating ? 6.0 : 0.0);
    p.color = beak;
    final top = Path()
      ..moveTo(90, 100)
      ..quadraticBezierTo(100, 94, 110, 100)
      ..lineTo(100, 113)
      ..close();
    canvas.drawPath(top, p);
    if (open > 0.5) {
      p.color = const Color(0xFFE07B39);
      final bottom = Path()
        ..moveTo(93, 106)
        ..quadraticBezierTo(100, 106 + open * 1.6, 107, 106)
        ..close();
      canvas.drawPath(bottom, p);
    }
    // Bow tie
    p.color = tie;
    final left = Path()
      ..moveTo(100, 176 - 14)
      ..lineTo(82, 168 - 14)
      ..lineTo(82, 186 - 14)
      ..close();
    final right = Path()
      ..moveTo(100, 176 - 14)
      ..lineTo(118, 168 - 14)
      ..lineTo(118, 186 - 14)
      ..close();
    canvas.drawPath(left, p);
    canvas.drawPath(right, p);
    p.color = const Color(0xFFE05D8A);
    canvas.drawCircle(const Offset(100, 162), 5, p);
    // Listening / thinking indicators
    if (mood == BuddyMood.listening) {
      final w = Paint()
        ..color = AppColors.green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 3; i++) {
        final r = 10.0 + i * 8 + (t * 8);
        canvas.drawArc(Rect.fromCircle(center: const Offset(168, 70), radius: r), -0.6, 1.2, false,
            w..color = AppColors.green.withValues(alpha: (1 - i / 3) * 0.8));
      }
    }
    if (mood == BuddyMood.thinking) {
      p.color = Colors.white;
      final stroke = Paint()
        ..color = AppColors.lavender
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final (o, r) in [(const Offset(160, 50), 5.0), (const Offset(172, 34), 8.0), (const Offset(186, 14), 12.0)]) {
        canvas.drawCircle(o.translate(0, sin(phase) * 2), r, p);
        canvas.drawCircle(o.translate(0, sin(phase) * 2), r, stroke);
      }
    }
    if (mood == BuddyMood.celebrating || mood == BuddyMood.encouraging) {
      final colors = [AppColors.gold, AppColors.pink, AppColors.blue, AppColors.green];
      for (var i = 0; i < 6; i++) {
        final a = phase + i * pi / 3;
        final o = Offset(100 + cos(a) * 92, 70 + sin(a) * 40);
        _star(canvas, o, 6 + (i % 2) * 3.0, Paint()..color = colors[i % colors.length]);
      }
    }
    canvas.restore();
  }

  void _star(Canvas c, Offset o, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -pi / 2 + i * pi / 5;
      final pt = o + Offset(cos(a) * rr, sin(a) * rr);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(path..close(), p);
  }

  @override
  bool shouldRepaint(BuddyPainter old) => old.t != t || old.mood != mood;
}

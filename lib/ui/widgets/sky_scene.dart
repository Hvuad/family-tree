import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../state/app_state.dart';
import '../theme.dart';

/// Animated storybook background: sky, sun or moon, ink-wash mountains,
/// drifting clouds, glowing lanterns and falling blossoms.
class SkyScene extends StatefulWidget {
  const SkyScene({super.key, this.child, this.lanterns = true, this.mountains = true, this.style = TreeStyle.storybook});
  final Widget? child;

  /// Lantern night, ink scroll and galaxy have their own scenery.
  final TreeStyle style;
  final bool lanterns;
  final bool mountains;

  @override
  State<SkyScene> createState() => _SkySceneState();
}

class _SkySceneState extends State<SkyScene> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);
  double _offset = 0;

  @override
  void initState() {
    super.initState();
    _offset = Random().nextDouble() * 100;
    _ticker = createTicker((d) => _time.value = _offset + d.inMicroseconds / 1e6);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = context.reduceMotion;
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
        child: CustomPaint(
          painter: _SkyPainter(_time, context.isDark, widget.lanterns, widget.mountains, widget.style),
        ),
      ),
      if (widget.child != null) widget.child!,
    ]);
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.time, this.dark, this.lanterns, this.mountains, this.style) : super(repaint: time);
  final TreeStyle style;
  final ValueNotifier<double> time;
  final bool dark, lanterns, mountains;

  static final _rng = Random(7);
  static final _stars = List.generate(90, (_) => (_rng.nextDouble(), _rng.nextDouble() * .6, _rng.nextDouble()));
  static final _clouds = List.generate(6, (i) => (_rng.nextDouble(), .06 + _rng.nextDouble() * .3, .6 + _rng.nextDouble() * .8, 6 + _rng.nextDouble() * 10));
  static final _lanterns = List.generate(9, (i) => (_rng.nextDouble(), _rng.nextDouble(), .55 + _rng.nextDouble() * .7, _rng.nextDouble() * 6));
  static final _petals = List.generate(26, (i) => (_rng.nextDouble(), _rng.nextDouble(), .5 + _rng.nextDouble(), _rng.nextDouble() * 6));

  @override
  void paint(Canvas canvas, Size size) {
    switch (style) {
      case TreeStyle.storybook || TreeStyle.compact:
        _storybook(canvas, size);
      case TreeStyle.lantern:
        _lanternNight(canvas, size);
      case TreeStyle.ink:
        _inkScroll(canvas, size);
      case TreeStyle.galaxy:
        _galaxy(canvas, size);
    }
  }

  // ---------------------------------------------------------------- lantern night
  static final _sparks = List.generate(60, (_) => (_rng.nextDouble(), _rng.nextDouble(), _rng.nextDouble()));
  static final _manyLanterns = List.generate(18, (i) => (_rng.nextDouble(), _rng.nextDouble(), .5 + _rng.nextDouble() * .9, _rng.nextDouble() * 6));

  void _lanternNight(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A0610), Color(0xFF4A0E1C), Color(0xFF7E1726)],
        ).createShader(rect),
    );
    // Moon with a warm halo.
    final moon = Offset(w * .15, h * .14);
    final r = min(w, h) * .07;
    canvas.drawCircle(moon, r * 4, Paint()..shader = RadialGradient(colors: [const Color(0x55FFD27A), Colors.transparent]).createShader(Rect.fromCircle(center: moon, radius: r * 4)));
    canvas.drawCircle(moon, r, Paint()..color = const Color(0xFFFFE6A8));
    // Gold sparkles.
    for (final (x, y, ph) in _sparks) {
      final a = .2 + .8 * (0.5 + 0.5 * sin(t * 2.3 + ph * 30));
      canvas.drawCircle(Offset(x * w, ((y * h) - t * 6 * (0.3 + ph)) % h), .8 + ph * 1.6, Paint()..color = Pal.gold.withValues(alpha: a * .8));
    }
    // Rooftop silhouettes.
    final roof = Paint()..color = const Color(0xFF12030A);
    final base = h * .9;
    final path = Path()..moveTo(0, h);
    for (double x = 0; x <= w; x += w / 7) {
      final rw = w / 7;
      path
        ..lineTo(x, base)
        ..quadraticBezierTo(x + rw * .1, base - h * .05, x + rw * .5, base - h * .07)
        ..quadraticBezierTo(x + rw * .9, base - h * .05, x + rw, base);
    }
    path
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(path, roof);
    // Lots of lanterns.
    for (final (x, y, s, ph) in _manyLanterns) {
      final yy = ((y * (h + 200) - t * 12 * s) % (h + 200)) - 100;
      _lantern(canvas, Offset(x * w + sin(t * .6 + ph) * 22, yy), 20 * s, sin(t * 1.3 + ph) * .14, true);
    }
  }

  // ---------------------------------------------------------------- ink scroll
  static final _birds = List.generate(5, (_) => (_rng.nextDouble(), .08 + _rng.nextDouble() * .25, .6 + _rng.nextDouble() * .6));

  void _inkScroll(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFFF4ECDA));
    // Paper fibres.
    final fibre = Paint()
      ..color = const Color(0xFFD9CBAE).withValues(alpha: .35)
      ..strokeWidth = .7;
    final rng = Random(3);
    for (var i = 0; i < 140; i++) {
      final x = rng.nextDouble() * w, y = rng.nextDouble() * h;
      canvas.drawLine(Offset(x, y), Offset(x + 6 + rng.nextDouble() * 14, y + rng.nextDouble() * 3), fibre);
    }
    // Red sun.
    canvas.drawCircle(Offset(w * .8, h * .2), min(w, h) * .07, Paint()..color = Pal.cinnabar.withValues(alpha: .85));
    // Ink-wash mountains, soft edges.
    const greys = [Color(0x33303030), Color(0x55303030), Color(0x88202020)];
    for (var i = 0; i < 3; i++) {
      final baseY = h * (.62 + i * .1);
      final path = Path()..moveTo(0, h);
      for (double x = 0; x <= w + 6; x += 6) {
        final y = baseY - (pow(sin(x / w * pi * (1.6 + i * .9) + i * 2.1).abs(), 2.2) * h * (.22 - i * .05)) - sin(x / w * pi * 9 + i) * h * .01;
        path.lineTo(x, y);
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(path, Paint()..color = greys[i]..maskFilter = MaskFilter.blur(BlurStyle.normal, 6.0 - i * 2));
    }
    // Birds.
    final bird = Paint()
      ..color = const Color(0xCC202020)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final (x, y, s) in _birds) {
      final bx = ((x * (w + 100) + t * 18 * s) % (w + 100)) - 50;
      final by = y * h + sin(t * 1.5 + x * 10) * 6;
      final flap = sin(t * 6 * s + x * 20) * 4;
      final p = Path()
        ..moveTo(bx - 9 * s, by - flap)
        ..quadraticBezierTo(bx - 4 * s, by - 4 * s, bx, by)
        ..quadraticBezierTo(bx + 4 * s, by - 4 * s, bx + 9 * s, by - flap);
      canvas.drawPath(p, bird);
    }
  }

  // ---------------------------------------------------------------- galaxy
  static final _deepStars = List.generate(220, (_) => (_rng.nextDouble(), _rng.nextDouble(), _rng.nextDouble()));

  void _galaxy(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF03031A), Color(0xFF120A3A), Color(0xFF04162E)],
        ).createShader(rect),
    );
    // Nebulae.
    for (final (cx, cy, r, c) in [
      (.25, .3, .45, const Color(0x558A5CF6)),
      (.75, .65, .5, const Color(0x4014A3B8)),
      (.6, .2, .3, const Color(0x33E35D8C)),
    ]) {
      final o = Offset(cx * w + sin(t * .05 + cx * 9) * 20, cy * h);
      final rr = r * max(w, h);
      canvas.drawCircle(o, rr, Paint()..shader = RadialGradient(colors: [c, Colors.transparent]).createShader(Rect.fromCircle(center: o, radius: rr)));
    }
    // Stars.
    final p = Paint();
    for (final (x, y, ph) in _deepStars) {
      final a = .3 + .7 * (0.5 + 0.5 * sin(t * (1 + ph * 2) + ph * 40));
      p.color = Color.lerp(Colors.white, const Color(0xFFBFE6FF), ph)!.withValues(alpha: a);
      canvas.drawCircle(Offset(x * w, y * h), .5 + ph * 1.4, p);
    }
    // A shooting star every ~7 seconds.
    final cyc = (t % 7) / 7;
    if (cyc < .12) {
      final k = cyc / .12;
      final start = Offset(w * (.2 + (t ~/ 7 % 3) * .25), h * .1);
      final head = start + Offset(w * .25, h * .18) * k;
      canvas.drawLine(head - Offset(w * .06, h * .045), head,
          Paint()..shader = LinearGradient(colors: [Colors.transparent, Colors.white.withValues(alpha: 1 - k)]).createShader(Rect.fromPoints(head - Offset(w * .06, h * .045), head))..strokeWidth = 2);
    }
  }

  void _storybook(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;

    // Sky
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Pal.night1, Color(0xFF1E1A4D), Pal.night2]
              : const [Color(0xFFFFC39A), Color(0xFFFFE2C4), Pal.paper],
          stops: const [0, .55, 1],
        ).createShader(rect),
    );

    // Stars
    if (dark) {
      final p = Paint()..color = Colors.white;
      for (final (x, y, ph) in _stars) {
        final a = .35 + .65 * (0.5 + 0.5 * sin(t * 1.7 + ph * 20));
        p.color = Colors.white.withValues(alpha: a * .9);
        canvas.drawCircle(Offset(x * w, y * h), 0.6 + ph * 1.3, p);
      }
    }

    // Sun / moon
    final orb = Offset(w * .82, h * .16);
    final orbR = min(w, h) * .09;
    canvas.drawCircle(
      orb,
      orbR * 3.2,
      Paint()
        ..shader = RadialGradient(colors: [
          (dark ? const Color(0xFFFFF4C9) : const Color(0xFFFFF1C2)).withValues(alpha: dark ? .25 : .7),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: orb, radius: orbR * 3.2)),
    );
    canvas.drawCircle(orb, orbR, Paint()..color = dark ? const Color(0xFFFFF4C9) : const Color(0xFFFFE08A));
    if (dark) {
      canvas.drawCircle(orb + Offset(orbR * .45, -orbR * .2), orbR * .92, Paint()..color = const Color(0xFF1E1A4D));
    }

    // Clouds
    for (final (x, y, s, speed) in _clouds) {
      final cw = 160.0 * s;
      final cx = ((x * (w + cw * 2) + t * speed) % (w + cw * 2)) - cw;
      _cloud(canvas, Offset(cx, y * h), s, dark);
    }

    // Mountains
    if (mountains) {
      final layers = dark
          ? const [Color(0xFF3A2F7A), Color(0xFF2E2563), Color(0xFF231C4E)]
          : const [Color(0xFFF6C9A6), Color(0xFFEDA987), Color(0xFFDB8B6C)];
      for (var i = 0; i < 3; i++) {
        final base = h * (.70 + i * .08);
        final path = Path()..moveTo(0, h);
        for (double x = 0; x <= w + 8; x += 8) {
          final y = base -
              (sin(x / w * pi * (2.2 + i) + i * 1.7) * .5 + .5) * h * (.12 - i * .025) -
              sin(x / w * pi * (7 + i * 3) + i) * h * .012;
          path.lineTo(x, y);
        }
        path
          ..lineTo(w, h)
          ..close();
        canvas.drawPath(path, Paint()..color = layers[i].withValues(alpha: .85));
      }
    }

    // Lanterns
    if (lanterns) {
      for (final (x, y, s, ph) in _lanterns) {
        final yy = ((y * (h + 200) - t * 9 * s) % (h + 200)) - 100;
        final xx = x * w + sin(t * .6 + ph) * 18;
        _lantern(canvas, Offset(xx, yy), 18 * s, sin(t * 1.2 + ph) * .12, dark);
      }
    }

    // Petals
    final petal = Paint();
    for (final (x, y, s, ph) in _petals) {
      final yy = (y * (h + 40) + t * 22 * s) % (h + 40) - 20;
      final xx = (x * w + sin(t * .8 + ph) * 40 + t * 6) % w;
      petal.color = (dark ? const Color(0xFFFFD6E8) : const Color(0xFFFF9EBB)).withValues(alpha: .75);
      canvas.save();
      canvas.translate(xx, yy);
      canvas.rotate(t * s + ph);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 9 * s, height: 5 * s), petal);
      canvas.restore();
    }
  }

  void _cloud(Canvas c, Offset o, double s, bool dark) {
    final p = Paint()..color = (dark ? const Color(0xFF4B4290) : Colors.white).withValues(alpha: dark ? .35 : .8);
    for (final (dx, dy, r) in const [(0.0, 0.0, 28.0), (30.0, -12.0, 34.0), (64.0, 0.0, 26.0), (32.0, 8.0, 30.0)]) {
      c.drawCircle(o + Offset(dx * s, dy * s), r * s, p);
    }
  }

  void _lantern(Canvas c, Offset o, double r, double sway, bool dark) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(sway);
    // glow
    c.drawCircle(
      Offset.zero,
      r * 3,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFB347).withValues(alpha: dark ? .45 : .25),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 3)),
    );
    // string
    c.drawLine(Offset(0, -r * 1.3), Offset(0, -r * 2.2), Paint()..color = Pal.goldDeep..strokeWidth = 1.2);
    // body
    final body = Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 1.7);
    c.drawOval(
      body,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.3),
          colors: [Color(0xFFFF5A4E), Pal.cinnabar, Pal.cinnabarDeep],
        ).createShader(body),
    );
    // ribs
    final rib = Paint()
      ..color = Pal.cinnabarDeep.withValues(alpha: .6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: r, height: r * 1.7), rib);
    // caps
    final cap = Paint()..color = Pal.gold;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, -r * .9), width: r, height: r * .3), const Radius.circular(2)), cap);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, r * .9), width: r, height: r * .3), const Radius.circular(2)), cap);
    // tassel
    c.drawLine(Offset(0, r * 1.05), Offset(0, r * 1.7), Paint()..color = Pal.gold..strokeWidth = 2);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) =>
      old.dark != dark || old.lanterns != lanterns || old.mountains != mountains || old.style != style;
}

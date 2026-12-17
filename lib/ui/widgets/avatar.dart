import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../audio/sfx.dart';
import '../../models/person.dart';
import '../theme.dart';

enum Mood { neutral, happy, sad }

/// A person's avatar: their photo in a bouncing ring, or a cartoon
/// character that breathes, blinks, and hops when tapped.
class PersonAvatar extends StatefulWidget {
  const PersonAvatar({
    super.key,
    required this.person,
    this.size = 72,
    this.ring = Pal.gold,
    this.mood = Mood.neutral,
    this.interactive = true,
    this.showAge = false,
  });

  /// Shows the age as a small gold badge (living people with a birth year).
  final bool showAge;

  final Person? person;
  final double size;
  final Color ring;
  final Mood mood;
  final bool interactive;

  @override
  State<PersonAvatar> createState() => _PersonAvatarState();
}

class _PersonAvatarState extends State<PersonAvatar> with TickerProviderStateMixin {
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 2200 + Random().nextInt(900)),
  );
  late final AnimationController _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  Timer? _blinkTimer;
  bool _blink = false;
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = context.reduceMotion;
    if (_still) {
      _breathe.stop();
      _blinkTimer?.cancel();
    } else {
      if (!_breathe.isAnimating) _breathe.repeat(reverse: true);
      if (_blinkTimer == null || !_blinkTimer!.isActive) _scheduleBlink();
    }
  }

  @override
  void didUpdateWidget(PersonAvatar old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood && widget.mood != Mood.neutral && !_still) _hop.forward(from: 0);
  }

  void _scheduleBlink() {
    _blinkTimer = Timer(Duration(milliseconds: 1800 + Random().nextInt(3200)), () {
      if (!mounted) return;
      setState(() => _blink = true);
      _blinkTimer = Timer(const Duration(milliseconds: 130), () {
        if (mounted) setState(() => _blink = false);
        if (mounted && !_still) _scheduleBlink();
      });
    });
  }

  @override
  void dispose() {
    _breathe.dispose();
    _hop.dispose();
    _blinkTimer?.cancel();
    super.dispose();
  }

  void _tap() {
    if (_still) return;
    sfx(Sfx.pop);
    _hop.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final s = widget.size;
    return GestureDetector(
      onTap: widget.interactive ? _tap : null,
      child: AnimatedBuilder(
        animation: Listenable.merge([_breathe, _hop]),
        builder: (context, _) {
          final b = Curves.easeInOut.transform(_breathe.value);
          final h = _hop.value;
          final jump = sin(h * pi) * s * .22;
          final wiggle = sin(h * pi * 4) * (1 - h) * .18;
          final squash = h > 0 && h < 1 ? 1 + sin(h * pi * 2) * .06 : 1.0;
          return Transform.translate(
            offset: Offset(0, -jump),
            child: Transform.rotate(
              angle: wiggle,
              child: Transform.scale(
                scaleX: squash,
                scaleY: 2 - squash,
                child: SizedBox(
                  width: s,
                  height: s,
                  child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                    // Ring with a rotating gradient sheen
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          transform: GradientRotation(_breathe.value * pi),
                          colors: [widget.ring, Colors.white, widget.ring, Color.lerp(widget.ring, Colors.black, .2)!, widget.ring],
                        ),
                        boxShadow: [BoxShadow(color: widget.ring.withValues(alpha: .45), blurRadius: s * .18, offset: Offset(0, s * .06))],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(s * .06),
                      child: ClipOval(
                        child: p?.photo != null
                            ? Transform.scale(
                                scale: 1 + b * .03,
                                child: Image.memory(p!.photo!, fit: BoxFit.cover, width: s, height: s, gaplessPlayback: true),
                              )
                            : CustomPaint(
                                size: Size.square(s),
                                painter: _CartoonPainter(p, b, _blink, widget.mood, context.isDark),
                              ),
                      ),
                    ),
                    if (widget.showAge && p != null && p.alive && p.ageIn() != null)
                      Positioned(
                        left: -s * .02,
                        bottom: -s * .02,
                        child: Container(
                          key: Key('age-${p.id}'),
                          constraints: BoxConstraints(minWidth: s * .34, minHeight: s * .34),
                          padding: EdgeInsets.symmetric(horizontal: s * .05),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE08A), Pal.gold]),
                            borderRadius: BorderRadius.circular(s),
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: const [BoxShadow(color: Pal.goldDeep, offset: Offset(0, 2))],
                          ),
                          child: Text('${p.ageIn()}', style: Fonts.display(s * .15, color: Pal.ink, w: FontWeight.w700)),
                        ),
                      ),
                    if (p != null && !p.alive)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: EdgeInsets.all(s * .04),
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: Text('🕯️', style: TextStyle(fontSize: s * .16)),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CartoonPainter extends CustomPainter {
  _CartoonPainter(this.p, this.breath, this.blink, this.mood, this.dark);
  final Person? p;
  final double breath;
  final bool blink, dark;
  final Mood mood;

  static const _skins = [Color(0xFFFFE0C2), Color(0xFFF8D1A8), Color(0xFFEFC193), Color(0xFFE2AE7E), Color(0xFFFFD7B5)];
  static const _shirts = [Pal.cinnabar, Pal.jade, Pal.sky, Pal.violet, Pal.tangerine, Pal.rose, Color(0xFF14A3B8)];
  static const _bgs = [Color(0xFFFFF1D6), Color(0xFFE3F6EE), Color(0xFFE4EEFC), Color(0xFFF1E9FF), Color(0xFFFFE6EF)];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final hash = (p?.id.hashCode ?? 3).abs();
    final female = p?.gender == Gender.female;
    final age = p?.birthYear == null ? 30 : DateTime.now().year - p!.birthYear!;
    final elder = age >= 60, child = age < 15;

    // Background
    canvas.drawRect(Offset.zero & size, Paint()..color = dark ? const Color(0xFF3A3470) : _bgs[hash % _bgs.length]);

    final skin = _skins[hash % _skins.length];
    final shirt = _shirts[(hash ~/ 7) % _shirts.length];
    final hairColor = elder
        ? const Color(0xFFD9D9E0)
        : [const Color(0xFF2B1B17), const Color(0xFF4A2E1F), const Color(0xFF1E1E2A)][hash % 3];

    final headR = s * (child ? .27 : .25);
    final head = Offset(s * .5, s * (.46 - breath * .012));

    // Body / shirt
    final bodyTop = s * (.74 - breath * .01);
    final body = RRect.fromRectAndCorners(
      Rect.fromLTRB(s * .18, bodyTop, s * .82, s * 1.15),
      topLeft: Radius.circular(s * .2),
      topRight: Radius.circular(s * .2),
    );
    canvas.drawRRect(body, Paint()..color = shirt);
    // collar (mandarin style)
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s * .5, bodyTop + s * .03), width: s * .2, height: s * .07), Radius.circular(s * .03)),
      Paint()..color = Color.lerp(shirt, Colors.white, .5)!,
    );
    canvas.drawCircle(Offset(s * .5, bodyTop + s * .14), s * .018, Paint()..color = Pal.gold);

    // Long hair behind (female)
    final hair = Paint()..color = hairColor;
    if (female && !elder) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: head + Offset(0, headR * .45), width: headR * 2.35, height: headR * 2.3), Radius.circular(headR)),
        hair,
      );
    }
    // Neck + head
    canvas.drawRect(Rect.fromCenter(center: Offset(s * .5, bodyTop - s * .02), width: s * .12, height: s * .08), Paint()..color = Color.lerp(skin, Colors.brown, .12)!);
    canvas.drawCircle(head, headR, Paint()..color = skin);
    // ears
    canvas.drawCircle(head + Offset(-headR * .98, headR * .1), headR * .18, Paint()..color = skin);
    canvas.drawCircle(head + Offset(headR * .98, headR * .1), headR * .18, Paint()..color = skin);

    // Hair on top
    final top = Path()
      ..addArc(Rect.fromCircle(center: head, radius: headR * 1.04), pi * 1.02, pi * .96);
    if (female) {
      top
        ..moveTo(head.dx - headR * 1.02, head.dy)
        ..quadraticBezierTo(head.dx - headR * .2, head.dy - headR * .2, head.dx + headR * .3, head.dy - headR * .75)
        ..quadraticBezierTo(head.dx + headR * .6, head.dy - headR * .3, head.dx + headR * 1.02, head.dy);
    } else {
      top
        ..moveTo(head.dx - headR * 1.02, head.dy - headR * .1)
        ..lineTo(head.dx - headR * .6, head.dy - headR * .55)
        ..lineTo(head.dx - headR * .1, head.dy - headR * .38)
        ..lineTo(head.dx + headR * .5, head.dy - headR * .6)
        ..lineTo(head.dx + headR * 1.02, head.dy - headR * .1);
    }
    canvas.drawPath(top, hair);
    if (female && elder) {
      canvas.drawCircle(head + Offset(0, -headR * 1.12), headR * .36, hair); // bun
    }
    if (child && !female) {
      final tuft = Path()
        ..moveTo(head.dx, head.dy - headR)
        ..quadraticBezierTo(head.dx + headR * .3, head.dy - headR * 1.5, head.dx + headR * .45, head.dy - headR * 1.2);
      canvas.drawPath(tuft, Paint()..color = hairColor..style = PaintingStyle.stroke..strokeWidth = s * .025..strokeCap = StrokeCap.round);
    }

    // Eyes
    final eyeY = head.dy + headR * .12;
    final eyeDx = headR * .4;
    final eyeR = headR * (child ? .15 : .12);
    final ink = Paint()..color = const Color(0xFF2B1B17);
    for (final dx in [-eyeDx, eyeDx]) {
      final c = Offset(head.dx + dx, eyeY);
      if (blink || mood == Mood.happy) {
        final arc = Path()..addArc(Rect.fromCircle(center: c + Offset(0, eyeR * .4), radius: eyeR), pi * 1.1, pi * .8);
        canvas.drawPath(arc, Paint()..color = ink.color..style = PaintingStyle.stroke..strokeWidth = s * .018..strokeCap = StrokeCap.round);
      } else {
        canvas.drawCircle(c, eyeR, ink);
        canvas.drawCircle(c + Offset(-eyeR * .3, -eyeR * .35), eyeR * .38, Paint()..color = Colors.white);
      }
      if (mood == Mood.sad) {
        canvas.drawLine(c + Offset(-eyeR * 1.3, -eyeR * 1.6 + (dx < 0 ? eyeR * .6 : 0)),
            c + Offset(eyeR * 1.3, -eyeR * 1.6 + (dx < 0 ? 0 : eyeR * .6)),
            Paint()..color = hairColor..strokeWidth = s * .015..strokeCap = StrokeCap.round);
      }
    }
    if (elder) {
      final g = Paint()
        ..color = const Color(0xFF6B4E3D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .012;
      canvas.drawCircle(Offset(head.dx - eyeDx, eyeY), eyeR * 2, g);
      canvas.drawCircle(Offset(head.dx + eyeDx, eyeY), eyeR * 2, g);
      canvas.drawLine(Offset(head.dx - eyeDx + eyeR * 2, eyeY), Offset(head.dx + eyeDx - eyeR * 2, eyeY), g);
    }

    // Blush
    final blush = Paint()..color = const Color(0xFFFF8FA3).withValues(alpha: .55);
    canvas.drawOval(Rect.fromCenter(center: Offset(head.dx - headR * .62, eyeY + headR * .32), width: headR * .36, height: headR * .2), blush);
    canvas.drawOval(Rect.fromCenter(center: Offset(head.dx + headR * .62, eyeY + headR * .32), width: headR * .36, height: headR * .2), blush);

    // Mouth
    final mY = head.dy + headR * .55;
    final mouth = Paint()
      ..color = const Color(0xFF8C2F39)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * .018
      ..strokeCap = StrokeCap.round;
    switch (mood) {
      case Mood.happy:
        final m = Path()
          ..moveTo(head.dx - headR * .3, mY - headR * .05)
          ..quadraticBezierTo(head.dx, mY + headR * .45, head.dx + headR * .3, mY - headR * .05)
          ..close();
        canvas.drawPath(m, Paint()..color = const Color(0xFF8C2F39));
        canvas.drawOval(Rect.fromCenter(center: Offset(head.dx, mY + headR * .18), width: headR * .25, height: headR * .12), Paint()..color = const Color(0xFFFF7A8A));
      case Mood.sad:
        canvas.drawArc(Rect.fromCenter(center: Offset(head.dx, mY + headR * .2), width: headR * .5, height: headR * .3), pi * 1.15, pi * .7, false, mouth);
      case Mood.neutral:
        canvas.drawArc(Rect.fromCenter(center: Offset(head.dx, mY - headR * .08), width: headR * .45, height: headR * .3), pi * .15, pi * .7, false, mouth);
    }
  }

  @override
  bool shouldRepaint(_CartoonPainter o) =>
      o.breath != breath || o.blink != blink || o.mood != mood || o.p != p || o.dark != dark;
}

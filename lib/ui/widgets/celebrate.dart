import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../audio/sfx.dart';
import '../../i18n.dart';
import '../theme.dart';

const badgeIcons = {
  'first': '🌱',
  'streak5': '🔥',
  'streak10': '🐉',
  'paternal': '👴',
  'maternal': '👵',
  'hainan': '🥥',
  'collector': '🃏',
  'builder': '🌳',
  'allstars': '🌟',
};

/// Drops a medal banner from the top for each newly earned badge.
void celebrateBadges(BuildContext context, List<String> ids) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null || ids.isEmpty) return;
  final s = S.of(context);
  sfx(Sfx.levelup);
  for (final (i, id) in ids.indexed) {
    late OverlayEntry entry;
    var removed = false;
    entry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: 24 + i * 92.0,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                key: Key('badge-$id'),
                padding: const EdgeInsets.fromLTRB(12, 10, 22, 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Pal.gold, Color(0xFFFFD873)]),
                  borderRadius: BorderRadius.circular(40),
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [BoxShadow(color: Pal.goldDeep.withValues(alpha: .6), blurRadius: 24, offset: const Offset(0, 8))],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: Text(badgeIcons[id] ?? '🏅', style: const TextStyle(fontSize: 30)),
                  ).animate(onPlay: (c) => c.repeat()).rotate(begin: -.04, end: .04, duration: 300.ms, curve: Curves.easeInOut).then().rotate(begin: .04, end: -.04, duration: 300.ms),
                  const SizedBox(width: 12),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(s.newBadge, style: Fonts.body(12, color: Pal.ink.withValues(alpha: .7))),
                    Text(s.badgeName(id), style: Fonts.display(20, color: Pal.ink)),
                  ]),
                ]),
              )
                  .animate(delay: (i * 400).ms)
                  .slideY(begin: -2, end: 0, curve: Curves.elasticOut, duration: 900.ms)
                  .then(delay: 2200.ms)
                  .slideY(begin: 0, end: -2.5, curve: Curves.easeIn, duration: 400.ms)
                  .callback(callback: (_) {
                    if (removed) return;
                    removed = true;
                    entry.remove();
                  }),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
  }
}

/// A "+10" that floats up and fades away.
class FloatingScore extends StatelessWidget {
  const FloatingScore({super.key, required this.text, this.color = Pal.gold});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Fonts.display(40, color: color).copyWith(shadows: [
        const Shadow(color: Pal.ink, offset: Offset(0, 3)),
        Shadow(color: color.withValues(alpha: .6), blurRadius: 16),
      ]),
    )
        .animate()
        .scaleXY(begin: .3, end: 1.2, duration: 350.ms, curve: Curves.easeOutBack)
        .moveY(begin: 0, end: -80, duration: 1100.ms, curve: Curves.easeOut)
        .fadeOut(delay: 700.ms, duration: 400.ms);
  }
}

/// Coins that burst out from the centre.
class CoinBurst extends StatelessWidget {
  const CoinBurst({super.key, this.count = 10});
  final int count;

  @override
  Widget build(BuildContext context) {
    final rng = Random();
    return IgnorePointer(
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        for (var i = 0; i < count; i++)
          () {
            final a = rng.nextDouble() * 2 * pi;
            final d = 80 + rng.nextDouble() * 90;
            return const Icon(Icons.monetization_on_rounded, color: Pal.gold, size: 26, shadows: [Shadow(color: Pal.goldDeep, offset: Offset(0, 2))])
                .animate()
                .move(begin: Offset.zero, end: Offset(cos(a) * d, sin(a) * d - 40), duration: 700.ms, curve: Curves.easeOutCubic)
                .rotate(end: rng.nextDouble() * 2)
                .fadeOut(delay: 450.ms, duration: 300.ms);
          }(),
      ]),
    );
  }
}

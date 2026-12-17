import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../audio/sfx.dart';
import '../../i18n.dart';
import '../../kinship/terms.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import '../widgets/speak_button.dart';
import '../widgets/term_view.dart';

class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = S.of(context);
    final keys = AppState.collectibleKeys;
    final have = keys.where(app.cards.contains).length;
    return Scaffold(
      body: SkyScene(
        lanterns: false,
        child: SafeArea(
          child: Column(children: [
            GameTopBar(title: s.collection),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
              child: Column(children: [
                Text(s.cardsCount(have, keys.length), key: const Key('cardsCount'), style: Fonts.display(17, color: context.ink)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: have / keys.length),
                    duration: const Duration(milliseconds: 1200),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 12,
                      color: Pal.violet,
                      backgroundColor: Colors.white.withValues(alpha: .6),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(s.tapToFlip, style: Fonts.body(12, color: context.ink.withValues(alpha: .6))),
              ]),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 190,
                  childAspectRatio: .68,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                ),
                itemCount: keys.length,
                itemBuilder: (_, i) => _FlipCard(term: kinTerms[keys[i]]!, owned: app.cards.contains(keys[i]))
                    .animate()
                    .scale(delay: (min(i, 20) * 40).ms, curve: Curves.easeOutBack, duration: 500.ms)
                    .fadeIn(delay: (min(i, 20) * 40).ms),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _FlipCard extends StatefulWidget {
  const _FlipCard({required this.term, required this.owned});
  final KinTerm term;
  final bool owned;

  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Color get _color => switch (widget.term.category) {
        KinCategory.paternal => Pal.sky,
        KinCategory.maternal => Pal.rose,
        KinCategory.inlaw => Pal.violet,
        _ => Pal.jade,
      };

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return GestureDetector(
      key: Key('card-${widget.term.key}'),
      onTap: () {
        if (!widget.owned) {
          sfx(Sfx.wrong);
          return;
        }
        sfx(Sfx.flip);
        _c.isCompleted || _c.velocity > 0 ? _c.reverse() : _c.forward();
      },
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = Curves.easeInOutBack.transform(_c.value);
          final back = v > .5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0012)
              ..rotateY(v * pi),
            child: back
                ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(pi), child: _back(s))
                : _front(s),
          );
        },
      ),
    );
  }

  BoxDecoration _deco(Color c) => BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(c, Colors.white, .25)!, c]),
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: [BoxShadow(color: c.withValues(alpha: .45), blurRadius: 14, offset: const Offset(0, 6))],
      );

  Widget _front(S s) {
    if (!widget.owned) {
      return Container(
        decoration: _deco(const Color(0xFFB9B2AA)),
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.help_rounded, size: 54, color: Colors.white70),
          const SizedBox(height: 6),
          Text(s.th ? widget.term.relation : (kinTermEnglish[widget.term.key] ?? ''),
              textAlign: TextAlign.center, maxLines: 3, style: Fonts.body(12, color: Colors.white)),
        ]),
      );
    }
    return Container(
      decoration: _deco(_color),
      padding: const EdgeInsets.all(10),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(widget.term.hanzi.split(' / ').first, style: const TextStyle(fontSize: 40, color: Colors.white, fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.black26, offset: Offset(0, 2))])),
        const SizedBox(height: 6),
        Text(widget.term.thai, textAlign: TextAlign.center, style: Fonts.display(20, color: Colors.white)),
        const SizedBox(height: 4),
        Text(s.th ? widget.term.relation : (kinTermEnglish[widget.term.key] ?? ''),
            textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: Fonts.body(11.5, color: Colors.white.withValues(alpha: .9))),
      ]),
    ).animate(onPlay: (c) => c.repeat()).shimmer(delay: 3.seconds, duration: 1.2.seconds, color: Colors.white.withValues(alpha: .5));
  }

  Widget _back(S s) => Container(
        decoration: _deco(Pal.cinnabar),
        padding: const EdgeInsets.all(12),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          _line(s.thai, widget.term.thai, widget.term.thai),
          _line(s.teochew, '${widget.term.teochew} ${teochewMark(widget.term)}'.trim(), widget.term.teochew),
          _line(s.hainan, '${widget.term.hainan} ${hainanMark(widget.term)}'.trim(), widget.term.hainan),
          const SizedBox(height: 4),
          Center(child: Text(widget.term.hanzi, style: const TextStyle(fontSize: 22, color: Pal.gold, fontWeight: FontWeight.w700))),
        ]),
      );

  Widget _line(String label, String v, String say) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: Fonts.body(11, color: Colors.white70)),
              Text(v, style: Fonts.display(16, color: Colors.white)),
            ]),
          ),
          SpeakButton(text: say, size: 26, color: Pal.gold),
        ]),
      );
}

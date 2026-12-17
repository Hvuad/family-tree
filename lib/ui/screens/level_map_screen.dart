import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../audio/sfx.dart';
import '../../game/quiz.dart';
import '../../i18n.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import '../widgets/term_view.dart';
import 'quiz_screen.dart';

const levelEmoji = ['🏠', '👴', '👵', '💍', '🏮'];
const levelColors = [
  (Pal.jade, Pal.jadeDeep),
  (Pal.sky, Pal.skyDeep),
  (Pal.rose, Pal.roseDeep),
  (Pal.violet, Pal.violetDeep),
  (Pal.cinnabar, Pal.cinnabarDeep),
];

class LevelMapScreen extends StatefulWidget {
  const LevelMapScreen({super.key});

  @override
  State<LevelMapScreen> createState() => _LevelMapScreenState();
}

class _LevelMapScreenState extends State<LevelMapScreen> {
  bool _useSample = true;

  @override
  void initState() {
    super.initState();
    _useSample = context.read<AppState>().family.isEmpty;
  }

  void _start(int level) {
    final app = context.read<AppState>();
    final s = S.of(context);
    var fam = _useSample ? app.sample : app.family;
    var qs = buildQuiz(fam, level, app.quizLang);
    if (qs.length < 3 || eligible(fam, level, app.quizLang).length < 2) {
      if (!_useSample) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.notEnough)));
      }
      fam = app.sample;
      qs = buildQuiz(fam, level, app.quizLang);
    }
    pushGame(context, (_) => QuizScreen(level: level, family: fam, questions: qs));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = S.of(context);
    return Scaffold(
      body: SkyScene(
        child: SafeArea(
          child: Column(children: [
            GameTopBar(title: s.chooseLevel, trailing: [CoinCounter(value: app.points)]),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(s.practiceWith, style: Fonts.body(14, color: context.ink)),
                PillToggle<bool>(
                  values: const [true, false],
                  labels: [s.sampleFamily, s.myFamily],
                  value: _useSample,
                  onChanged: (v) => setState(() => _useSample = v),
                ),
                Text(s.quizLang, style: Fonts.body(14, color: context.ink)),
                PillToggle<TermLang>(
                  values: const [TermLang.thai, TermLang.teochew, TermLang.hainan],
                  labels: [for (final l in [TermLang.thai, TermLang.teochew, TermLang.hainan]) langName(s, l)],
                  value: app.quizLang == TermLang.all ? TermLang.teochew : app.quizLang,
                  onChanged: app.setQuizLang,
                ),
              ],
            ),
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                const step = 150.0;
                final w = min(c.maxWidth, 560.0);
                final h = step * levelCount + 120;
                Offset at(int i) => Offset(w / 2 + (i.isEven ? -1 : 1) * w * .2 * (i == 0 ? 0 : 1), h - 90 - i * step);
                return SingleChildScrollView(
                  reverse: true,
                  child: Center(
                    child: SizedBox(
                      width: w,
                      height: h,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Positioned.fill(child: CustomPaint(painter: _PathPainter([for (var i = 0; i < levelCount; i++) at(i)], context.isDark))),
                        for (var i = 0; i < levelCount; i++)
                          Positioned(
                            left: at(i).dx - 60,
                            top: at(i).dy - 60,
                            width: 120,
                            height: 150,
                            child: _LevelNode(
                              index: i,
                              name: s.levelNames[i],
                              stars: app.stars[i] ?? 0,
                              unlocked: app.levelUnlocked(i),
                              onTap: () => _start(i),
                            ).animate().scale(delay: (100 + (levelCount - i) * 90).ms, curve: Curves.elasticOut, duration: 900.ms),
                          ),
                      ]),
                    ),
                  ),
                );
              }),
            ),
          ]),
        ),
      ),
    );
  }
}

class _LevelNode extends StatelessWidget {
  const _LevelNode({required this.index, required this.name, required this.stars, required this.unlocked, required this.onTap});
  final int index, stars;
  final String name;
  final bool unlocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final (c, deep) = levelColors[index];
    Widget node = GameButton(
      key: Key('level-$index'),
      color: unlocked ? c : const Color(0xFFB9B2AA),
      deep: unlocked ? deep : const Color(0xFF8A837C),
      radius: 60,
      depth: 8,
      padding: const EdgeInsets.all(18),
      sound: unlocked ? Sfx.tap : Sfx.wrong,
      onTap: unlocked
          ? onTap
          : () => ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(s.locked))),
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: unlocked
              ? Text(levelEmoji[index], style: const TextStyle(fontSize: 34))
              : const Icon(Icons.lock_rounded, size: 34),
        ),
      ),
    );
    if (unlocked && stars == 0 && !context.reduceMotion) {
      node = node
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .moveY(begin: 0, end: -8, duration: 900.ms, curve: Curves.easeInOut);
    }
    return Column(children: [
      node,
      const SizedBox(height: 2),
      StarRow(stars: stars, size: 18),
      Text(
        '${s.level(index + 1)} · $name',
        maxLines: 1,
        overflow: TextOverflow.visible,
        softWrap: false,
        style: Fonts.display(13, color: context.ink).copyWith(shadows: [
          Shadow(color: (context.isDark ? Colors.black : Colors.white), blurRadius: 6),
        ]),
      ),
    ]);
  }
}

class _PathPainter extends CustomPainter {
  _PathPainter(this.pts, this.dark);
  final List<Offset> pts;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      path.cubicTo(a.dx, (a.dy + b.dy) / 2, b.dx, (a.dy + b.dy) / 2, b.dx, b.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = (dark ? Colors.white : const Color(0xFFB5652B)).withValues(alpha: .18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26
        ..strokeCap = StrokeCap.round,
    );
    // dotted stepping stones
    final dot = Paint()..color = (dark ? Colors.white : Colors.white).withValues(alpha: .9);
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 22) {
        final t = m.getTangentForOffset(d);
        if (t != null) canvas.drawCircle(t.position, 4, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) => old.pts != pts || old.dark != dark;
}

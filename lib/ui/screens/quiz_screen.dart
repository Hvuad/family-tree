import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../audio/sfx.dart';
import '../../game/quiz.dart';
import '../../i18n.dart';
import '../../models/family.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/celebrate.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import '../widgets/term_view.dart';
import 'level_map_screen.dart';

const _optionColors = [
  (Pal.sky, Pal.skyDeep),
  (Pal.rose, Pal.roseDeep),
  (Pal.jade, Pal.jadeDeep),
  (Pal.tangerine, Pal.tangerineDeep),
];

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, required this.level, required this.family, required this.questions});
  final int level;
  final Family family;
  final List<Question> questions;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late final ConfettiController _confetti = ConfettiController(duration: const Duration(milliseconds: 900));
  int _i = 0;
  int _correct = 0;
  String? _picked;
  int _burstKey = 0;
  int _gained = 0;
  bool _newCard = false;
  final List<String> _earned = [];

  Question get _q => widget.questions[_i];
  bool get _answered => _picked != null;

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  void _answer(String option) {
    if (_answered) return;
    final app = context.read<AppState>();
    final ok = option == _q.answer;
    final before = app.points;
    final hadCard = app.cards.contains(_q.cardKey);
    final earned = app.recordAnswer(correct: ok, cardKey: _q.cardKey, lang: app.quizLang);
    setState(() {
      _picked = option;
      _gained = app.points - before;
      _newCard = ok && !hadCard;
      if (ok) {
        _correct++;
        _burstKey++;
      }
    });
    if (ok) {
      sfx(Sfx.correct);
      Future.delayed(const Duration(milliseconds: 250), () => sfx(Sfx.coin));
      if (!context.reduceMotionNow) _confetti.play();
    } else {
      sfx(Sfx.wrong);
    }
    if (earned.isNotEmpty) {
      _earned.addAll(earned);
      celebrateBadges(context, earned);
    }
  }

  void _next() {
    if (_i + 1 >= widget.questions.length) {
      final app = context.read<AppState>();
      final (unlocked, earned) = app.finishLevel(widget.level, _correct);
      Navigator.of(context).pushReplacement(GameRoute((_) => ResultScreen(
            level: widget.level,
            correct: _correct,
            total: widget.questions.length,
            stars: _starsFor(_correct),
            unlocked: unlocked,
            badges: earned,
            family: widget.family,
          )));
      return;
    }
    setState(() {
      _i++;
      _picked = null;
      _newCard = false;
    });
  }

  int _starsFor(int c) => c >= questionsPerLevel
      ? 3
      : c >= (questionsPerLevel * .75).ceil()
          ? 2
          : c >= questionsPerLevel ~/ 2
              ? 1
              : 0;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = S.of(context);
    final q = _q;
    final ok = _picked == q.answer;
    final (lc, _) = levelColors[widget.level];

    return Scaffold(
      body: SkyScene(
        lanterns: false,
        child: SafeArea(
          child: Stack(children: [
            Column(children: [
              GameTopBar(title: '${s.level(widget.level + 1)} · ${s.levelNames[widget.level]}', trailing: [
                if (app.streak >= 2)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: Pal.tangerine, borderRadius: BorderRadius.circular(20)),
                      child: Text('🔥 ${app.streak}', style: Fonts.display(15, color: Colors.white)),
                    ).animate(key: ValueKey(app.streak)).scale(curve: Curves.elasticOut, duration: 600.ms),
                  ),
                CoinCounter(value: app.points),
              ]),
              // progress
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Row(children: [
                  for (var k = 0; k < widget.questions.length; k++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOutCubic,
                        height: k == _i ? 12 : 8,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: k < _i || (k == _i && _answered) ? lc : (context.isDark ? Colors.white24 : Colors.white),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .08), blurRadius: 4)],
                        ),
                      ),
                    ),
                ]),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(children: [
                        _questionCard(context, s, q, ok, app),
                        const SizedBox(height: 20),
                        _options(context, q),
                        const SizedBox(height: 16),
                        if (_answered)
                          GameButton(
                            key: const Key('quizNext'),
                            color: Pal.gold,
                            deep: Pal.goldDeep,
                            onTap: _next,
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Text(_i + 1 >= widget.questions.length ? s.finish : s.next),
                              const SizedBox(width: 6),
                              const Icon(Icons.arrow_forward_rounded),
                            ]),
                          ).animate().scale(curve: Curves.elasticOut, duration: 700.ms),
                      ]),
                    ),
                  ),
                ),
              ),
            ]),
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confetti,
                blastDirectionality: BlastDirectionality.explosive,
                numberOfParticles: 28,
                gravity: .25,
                colors: const [Pal.cinnabar, Pal.gold, Pal.jade, Pal.sky, Pal.rose],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _questionCard(BuildContext context, S s, Question q, bool ok, AppState app) {
    final relation = s.th ? q.resolved.term.relation : q.resolved.relationEn;
    final card = PaperCard(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(children: [
        Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          PersonAvatar(
            key: ValueKey('q-$_i'),
            person: q.target,
            size: 132,
            ring: levelColors[widget.level].$1,
            mood: !_answered ? Mood.neutral : (ok ? Mood.happy : Mood.sad),
          ),
          if (_answered && ok) CoinBurst(key: ValueKey('burst$_burstKey')),
          if (_answered && ok) Positioned(top: -30, child: FloatingScore(key: ValueKey('score$_burstKey'), text: '+$_gained')),
        ]),
        const SizedBox(height: 10),
        Text(q.target.displayName, style: Fonts.display(22, color: context.ink)),
        if (q.target.fullName.isNotEmpty && q.target.name.trim().isNotEmpty)
          Text(q.target.fullName, style: Fonts.body(14, color: context.ink.withValues(alpha: .6))),
        if (s.ageLine(birthYear: q.target.birthYear, age: q.target.ageIn(), alive: q.target.alive) case final line?)
          Text('🎂 $line', style: Fonts.body(13, color: context.ink.withValues(alpha: .6))),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Pal.gold.withValues(alpha: .18),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(relation, key: const Key('quizRelation'), textAlign: TextAlign.center, style: Fonts.body(16, color: context.ink, w: FontWeight.w500)),
        ),
        const SizedBox(height: 12),
        Text('${s.whatDoYouCall} (${langName(s, app.quizLang == TermLang.all ? TermLang.teochew : app.quizLang)})',
            textAlign: TextAlign.center, style: Fonts.display(18, color: context.ink.withValues(alpha: .85))),
        AnimatedSize(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutBack,
          child: !_answered
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(children: [
                    Text(ok ? '🎉 ${s.correct}' : '😅 ${s.wrong}',
                        key: const Key('quizFeedback'), style: Fonts.display(22, color: ok ? Pal.jade : Pal.cinnabar)),
                    if (!ok) Text(s.answerWas(q.answer), style: Fonts.body(15, color: context.ink)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.isDark ? Colors.white10 : const Color(0xFFFFF4E0),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: TermTable(term: q.term, compact: true),
                    ),
                    if (_newCard)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Text('🃏', style: TextStyle(fontSize: 22)),
                          const SizedBox(width: 6),
                          Text(s.newCard, style: Fonts.display(16, color: Pal.violet)),
                        ]).animate().flipH(duration: 600.ms).then().shimmer(color: Pal.gold),
                      ),
                  ]),
                ),
        ),
      ]),
    );
    final animated = card.animate(key: ValueKey('card$_i')).slideX(begin: .4, curve: Curves.easeOutBack, duration: 450.ms).fadeIn();
    if (_answered && !ok && !context.reduceMotion) {
      return animated.animate(key: ValueKey('shake$_i')).shake(hz: 5, offset: const Offset(10, 0), duration: 500.ms);
    }
    return animated;
  }

  Widget _options(BuildContext context, Question q) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 420 ? 2 : 1;
      final w = (c.maxWidth - (cols - 1) * 12) / cols;
      return Wrap(spacing: 12, runSpacing: 4, children: [
        for (final (k, o) in q.options.indexed)
          SizedBox(
            width: w,
            child: () {
              final isAnswer = o == q.answer;
              final isPicked = o == _picked;
              var (col, deep) = _optionColors[k % 4];
              if (_answered) {
                if (isAnswer) {
                  (col, deep) = (Pal.jade, Pal.jadeDeep);
                } else if (isPicked) {
                  (col, deep) = (Pal.cinnabar, Pal.cinnabarDeep);
                } else {
                  (col, deep) = (const Color(0xFFC9C1B8), const Color(0xFF9A9188));
                }
              }
              Widget b = GameButton(
                key: Key('option-$k'),
                color: col,
                deep: deep,
                expand: true,
                sound: null,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                onTap: _answered ? null : () => _answer(o),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (_answered && isAnswer) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.check_circle_rounded)),
                  if (_answered && isPicked && !isAnswer) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.cancel_rounded)),
                  Flexible(child: Text(o, textAlign: TextAlign.center, style: Fonts.display(20, color: Colors.white))),
                ]),
              );
              if (_answered && !isAnswer && !isPicked) b = Opacity(opacity: .55, child: b);
              if (_answered && isAnswer && !context.reduceMotion) {
                b = b.animate().scaleXY(begin: 1, end: 1.06, duration: 250.ms, curve: Curves.easeOut).then().scaleXY(begin: 1.06, end: 1, duration: 250.ms);
              }
              return b
                  .animate(key: ValueKey('opt$_i-$k'))
                  .slideY(begin: .6, delay: (120 + k * 80).ms, curve: Curves.easeOutBack, duration: 500.ms)
                  .fadeIn(delay: (120 + k * 80).ms);
            }(),
          ),
      ]);
    });
  }
}

// ---------------------------------------------------------------- results

class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.level,
    required this.correct,
    required this.total,
    required this.stars,
    required this.unlocked,
    required this.badges,
    required this.family,
  });
  final int level, correct, total, stars;
  final bool unlocked;
  final List<String> badges;
  final Family family;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late final ConfettiController _c = ConfettiController(duration: const Duration(seconds: 3));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.stars > 0) {
        sfx(Sfx.levelup);
        if (!context.reduceMotionNow) _c.play();
      }
      for (var i = 0; i < widget.stars; i++) {
        Future.delayed(Duration(milliseconds: 300 + i * 350), () => sfx(Sfx.coin));
      }
      if (widget.badges.isNotEmpty) {
        Future.delayed(const Duration(milliseconds: 1400), () {
          if (mounted) celebrateBadges(context, widget.badges);
        });
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = context.watch<AppState>();
    return Scaffold(
      body: SkyScene(
        child: SafeArea(
          child: Stack(children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: PaperCard(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(levelEmoji[widget.level], style: const TextStyle(fontSize: 64))
                          .animate()
                          .scale(curve: Curves.elasticOut, duration: 1.seconds)
                          .then()
                          .shake(hz: 2, rotation: .08),
                      Text(s.levelComplete, key: const Key('resultTitle'), style: Fonts.display(30, color: context.ink)),
                      const SizedBox(height: 12),
                      StarRow(stars: widget.stars, size: 52, animate: !context.reduceMotion),
                      const SizedBox(height: 12),
                      Text(s.scoreOf(widget.correct, widget.total), key: const Key('resultScore'), style: Fonts.body(18, color: context.ink)),
                      const SizedBox(height: 8),
                      CoinCounter(value: app.points),
                      if (widget.unlocked)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Pal.violet, Pal.rose]),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text('🔓 ${s.levelUp}', style: Fonts.display(18, color: Colors.white)),
                          ).animate(delay: 1.4.seconds).scale(curve: Curves.elasticOut, duration: 900.ms).then().shimmer(duration: 1.2.seconds),
                        ),
                      const SizedBox(height: 22),
                      Wrap(spacing: 10, runSpacing: 6, alignment: WrapAlignment.center, children: [
                        GameButton(
                          key: const Key('playAgain'),
                          color: Pal.jade,
                          deep: Pal.jadeDeep,
                          onTap: () {
                            final qs = buildQuiz(widget.family, widget.level, app.quizLang);
                            Navigator.of(context).pushReplacement(
                                GameRoute((_) => QuizScreen(level: widget.level, family: widget.family, questions: qs)));
                          },
                          child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.replay_rounded), const SizedBox(width: 6), Text(s.playAgain)]),
                        ),
                        GameButton(
                          key: const Key('backToMap'),
                          color: Pal.sky,
                          deep: Pal.skyDeep,
                          onTap: () => Navigator.of(context).pop(),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.map_rounded), const SizedBox(width: 6), Text(s.backToMap)]),
                        ),
                      ]),
                    ]),
                  ),
                ).animate().scale(begin: const Offset(.6, .6), curve: Curves.easeOutBack, duration: 600.ms).fadeIn(),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _c,
                blastDirection: pi / 2,
                emissionFrequency: .08,
                numberOfParticles: 14,
                gravity: .2,
                colors: const [Pal.cinnabar, Pal.gold, Pal.jade, Pal.sky, Pal.rose, Pal.violet],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

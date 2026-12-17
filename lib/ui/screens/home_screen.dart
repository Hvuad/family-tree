import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../audio/sfx.dart';
import '../../i18n.dart';
import '../../models/person.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/celebrate.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import 'collection_screen.dart';
import 'glossary_screen.dart';
import 'level_map_screen.dart';
import 'settings_screen.dart';
import 'tree_screen.dart';

/// Grandpa, a grandchild and grandma waving on the home screen (decoration only).
final _mascots = [
  Person(id: 'mascot-gpa', name: 'อากง', gender: Gender.male, birthYear: 1935),
  Person(id: 'mascot-me', name: 'หลาน', gender: Gender.male, birthYear: 1995),
  Person(id: 'mascot-gma', name: 'อาม่า', gender: Gender.female, birthYear: 1938),
];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = S.of(context);
    final still = context.reduceMotion;
    final mascots = _mascots;

    final items = [
      (s.familyTree, s.familyTreeSub, '🌳', Pal.jade, Pal.jadeDeep, () => pushGame(context, (_) => const TreeScreen()), 'menuTree'),
      (s.play, s.playSub, '🎮', Pal.cinnabar, Pal.cinnabarDeep, () => pushGame(context, (_) => const LevelMapScreen()), 'menuPlay'),
      (s.collection, s.collectionSub, '🃏', Pal.violet, Pal.violetDeep, () => pushGame(context, (_) => const CollectionScreen()), 'menuCards'),
      (s.glossary, s.glossarySub, '📖', Pal.sky, Pal.skyDeep, () => pushGame(context, (_) => const GlossaryScreen()), 'menuGlossary'),
    ];

    return Scaffold(
      body: SkyScene(
        child: SafeArea(
          child: Column(children: [
            // HUD
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                CoinCounter(value: app.points),
                const SizedBox(width: 8),
                GestureDetector(
                  key: const Key('badgesChip'),
                  onTap: () => _showBadges(context),
                  child: CoinCounter(value: app.badges.length, icon: Icons.military_tech_rounded, color: Pal.rose),
                ),
                const Spacer(),
                RoundGameButton(
                  key: const Key('menuSettings'),
                  icon: Icons.settings_rounded,
                  tooltip: s.settings,
                  onTap: () => pushGame(context, (_) => const SettingsScreen()),
                ),
              ]).animate().fadeIn(duration: 400.ms).slideY(begin: -1, curve: Curves.easeOutBack),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(children: [
                      // Mascots
                      Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        for (final (i, m) in mascots.indexed)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: PersonAvatar(person: m, size: i == 1 ? 104 : 80, ring: [Pal.sky, Pal.gold, Pal.rose][i], mood: Mood.happy)
                                .animate()
                                .scale(delay: (200 + i * 150).ms, curve: Curves.elasticOut, duration: 1.seconds),
                          ),
                      ]),
                      const SizedBox(height: 10),
                      // Title
                      Text(
                        s.appTitle,
                        key: const Key('appTitle'),
                        textAlign: TextAlign.center,
                        style: Fonts.display(52, color: Pal.cinnabar, w: FontWeight.w700).copyWith(
                          shadows: const [
                            Shadow(color: Colors.white, offset: Offset(0, 3)),
                            Shadow(color: Pal.gold, offset: Offset(0, 6)),
                            Shadow(color: Color(0x55000000), offset: Offset(0, 10), blurRadius: 14),
                          ],
                        ),
                      )
                          .animate()
                          .scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 1.2.seconds)
                          .then()
                          .shimmer(duration: 2.seconds, color: Colors.white.withValues(alpha: .7))
                          .animate(onPlay: still ? null : (c) => c.repeat(reverse: true))
                          .moveY(begin: 0, end: -6, duration: 2.seconds, curve: Curves.easeInOut),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(color: Pal.ink.withValues(alpha: .78), borderRadius: BorderRadius.circular(20)),
                        child: Text(s.appSubtitle, textAlign: TextAlign.center, style: Fonts.body(14, color: Colors.white)),
                      ).animate().fadeIn(delay: 500.ms),
                      const SizedBox(height: 26),
                      // Menu
                      LayoutBuilder(builder: (context, c) {
                        final cols = c.maxWidth > 560 ? 2 : 1;
                        final w = (c.maxWidth - (cols - 1) * 14) / cols;
                        return Wrap(spacing: 14, runSpacing: 6, children: [
                          for (final (i, it) in items.indexed)
                            SizedBox(
                              width: w,
                              child: GameButton(
                                key: Key(it.$7),
                                color: it.$4,
                                deep: it.$5,
                                radius: 26,
                                depth: 8,
                                padding: const EdgeInsets.all(14),
                                onTap: it.$6,
                                child: Row(children: [
                                  Container(
                                    width: 58,
                                    height: 58,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: .25),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white.withValues(alpha: .5), width: 2),
                                    ),
                                    child: Text(it.$3, style: const TextStyle(fontSize: 30)),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(it.$1, style: Fonts.display(21, color: Colors.white)),
                                      Text(it.$2, style: Fonts.body(13, color: Colors.white.withValues(alpha: .9))),
                                    ]),
                                  ),
                                  const Icon(Icons.chevron_right_rounded, size: 30),
                                ]),
                              )
                                  .animate()
                                  .slideX(begin: i.isEven ? -.4 : .4, delay: (600 + i * 120).ms, curve: Curves.easeOutBack, duration: 600.ms)
                                  .fadeIn(delay: (600 + i * 120).ms),
                            ),
                        ]);
                      }),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  void _showBadges(BuildContext context) {
    sfx(Sfx.pop);
    showDialog(
      context: context,
      builder: (ctx) {
        final s = S.of(ctx);
        final have = ctx.watch<AppState>().badges;
        return Dialog(
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: PaperCard(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('🏅 ${s.badges}', style: Fonts.display(26, color: ctx.ink)),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
                      for (final (i, id) in allBadges.indexed)
                        SizedBox(
                          width: 140,
                          child: Column(children: [
                            Container(
                              width: 72,
                              height: 72,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: have.contains(id) ? const LinearGradient(colors: [Pal.gold, Color(0xFFFFE08A)]) : null,
                                color: have.contains(id) ? null : Colors.grey.withValues(alpha: .2),
                                boxShadow: have.contains(id) ? [BoxShadow(color: Pal.gold.withValues(alpha: .5), blurRadius: 16)] : null,
                              ),
                              child: Opacity(
                                opacity: have.contains(id) ? 1 : .3,
                                child: Text(badgeIcons[id]!, style: const TextStyle(fontSize: 36)),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(s.badgeName(id), textAlign: TextAlign.center, style: Fonts.display(14, color: ctx.ink)),
                            Text(s.badgeDesc(id), textAlign: TextAlign.center, style: Fonts.body(11.5, color: ctx.ink.withValues(alpha: .6))),
                          ]),
                        ).animate().scale(delay: (i * 60).ms, curve: Curves.elasticOut, duration: 700.ms),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

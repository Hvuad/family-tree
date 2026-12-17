import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../i18n.dart';
import '../../kinship/terms.dart';
import '../theme.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import '../widgets/speak_button.dart';
import '../widgets/term_view.dart';

/// Searchable table of every kinship term.
List<KinTerm> filterTerms(String query) {
  final q = query.trim().toLowerCase();
  return kinTermList.where((t) {
    if (t.key == 'self') return false;
    if (q.isEmpty) return true;
    return [t.thai, t.hanzi, t.teochew, t.hainan, t.relation, kinTermEnglish[t.key] ?? '']
        .any((v) => v.toLowerCase().contains(q));
  }).toList();
}

class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key});

  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final terms = filterTerms(_q);
    final cats = [KinCategory.close, KinCategory.paternal, KinCategory.maternal, KinCategory.inlaw];
    final catEn = {
      KinCategory.close: 'Close family',
      KinCategory.paternal: "Father's side",
      KinCategory.maternal: "Mother's side",
      KinCategory.inlaw: 'In-laws & nephews',
    };
    var n = 0;
    return Scaffold(
      body: SkyScene(
        lanterns: false,
        child: SafeArea(
          child: Column(children: [
            GameTopBar(title: s.glossary),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: TextField(
                  key: const Key('glossarySearch'),
                  decoration: InputDecoration(hintText: s.search, prefixIcon: const Icon(Icons.search_rounded)),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  for (final c in cats)
                    if (terms.any((t) => t.category == c)) ...[
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                            child: Text(s.th ? c.label : catEn[c]!, style: Fonts.display(20, color: context.ink)),
                          ),
                        ),
                      ),
                      for (final t in terms.where((t) => t.category == c))
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 720),
                            child: _row(context, s, t).animate().fadeIn(delay: (min(n++, 15) * 30).ms).slideX(begin: .08),
                          ),
                        ),
                    ],
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(s.approxHainan, textAlign: TextAlign.center, style: Fonts.body(12, color: context.ink.withValues(alpha: .6))),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, S s, KinTerm t) {
    final color = switch (t.category) {
      KinCategory.paternal => Pal.sky,
      KinCategory.maternal => Pal.rose,
      KinCategory.inlaw => Pal.violet,
      _ => Pal.jade,
    };
    return Container(
      key: Key('term-${t.key}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(0, 0, 14, 0),
      decoration: BoxDecoration(
        color: context.isDark ? Pal.nightCard.withValues(alpha: .92) : Colors.white.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: IntrinsicHeight(
        child: Row(children: [
          Container(width: 8, decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.horizontal(left: Radius.circular(18)))),
          const SizedBox(width: 12),
          SizedBox(
            width: 64,
            child: Center(child: Text(t.hanzi.split(' / ').first, style: const TextStyle(fontSize: 24, color: Pal.cinnabar, fontWeight: FontWeight.w700))),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.th ? t.relation : kinTermEnglish[t.key] ?? t.relation, style: Fonts.body(12.5, color: context.ink.withValues(alpha: .6))),
                const SizedBox(height: 2),
                Wrap(spacing: 14, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _pair(context, s.thai, t.thai, t.thai),
                  _pair(context, s.teochew, '${t.teochew} ${teochewMark(t)}'.trim(), t.teochew),
                  _pair(context, s.hainan, '${t.hainan} ${hainanMark(t)}'.trim(), t.hainan),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _pair(BuildContext context, String label, String v, String say) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: '$label ', style: Fonts.body(11.5, color: context.ink.withValues(alpha: .5))),
          TextSpan(text: v, style: Fonts.display(16, color: context.ink)),
        ])),
        if (say != noTerm) ...[const SizedBox(width: 4), SpeakButton(text: say, size: 24)],
      ]);
}

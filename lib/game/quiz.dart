import 'dart:math';

import '../kinship/engine.dart';
import '../kinship/terms.dart';
import '../models/family.dart';
import '../models/person.dart';
import '../state/app_state.dart';

class Question {
  Question({required this.target, required this.resolved, required this.term, required this.answer, required this.options});
  final Person target;
  final Resolved resolved;

  /// The term being asked (base term, or with prefix on the birth-order level).
  final KinTerm term;
  final String answer;
  final List<String> options;

  /// Key collected as a card when answered correctly.
  String get cardKey => resolved.baseKey;
}

String _text(KinTerm t, TermLang l) => switch (l) {
      TermLang.thai => t.thai,
      TermLang.hainan => t.hainan,
      _ => t.teochew,
    };

/// People in [f] that fit quiz [level] (0..4), as seen from "me".
List<Resolved> eligible(Family f, int level, [TermLang? lang]) {
  final me = f.me;
  if (me == null) return [];
  final e = KinshipEngine(f);
  final out = <Resolved>[];
  for (final p in f.people.values) {
    if (p.id == me.id) continue;
    final r = e.resolve(me, p);
    if (r == null || r.isFallback) continue;
    // Skip relatives with no known term in the quiz language.
    if (lang != null && _text(level == 4 ? r.term : kinTerms[r.baseKey]!, lang) == noTerm) continue;
    final cat = kinTerms[r.baseKey]!.category;
    final ok = switch (level) {
      0 => cat == KinCategory.close,
      1 => cat == KinCategory.paternal,
      2 => cat == KinCategory.maternal,
      3 => cat == KinCategory.inlaw,
      _ => r.rank != null,
    };
    if (ok) out.add(r);
  }
  return out;
}

/// Builds up to [count] questions. Empty when the family has no one fitting.
List<Question> buildQuiz(Family f, int level, TermLang lang, {Random? rng, int count = questionsPerLevel}) {
  rng ??= Random();
  final pool = eligible(f, level, lang)..shuffle(rng);
  if (pool.isEmpty) return [];
  final picks = <Resolved>[];
  while (picks.length < count) {
    final round = [...pool]..shuffle(rng);
    for (final r in round) {
      if (picks.length == count) break;
      // Avoid the same person twice in a row.
      if (picks.isNotEmpty && picks.last.chain.last.id == r.chain.last.id && pool.length > 1) continue;
      picks.add(r);
    }
  }

  return [
    for (final r in picks)
      () {
        final base = kinTerms[r.baseKey]!;
        final term = level == 4 ? r.term : base;
        final answer = _text(term, lang);
        final distract = <String>{};
        if (level == 4) {
          final ranks = List.generate(orderHanzi.length, (i) => i)..shuffle(rng);
          for (final i in ranks) {
            if (i == r.rank) continue;
            distract.add(_text(KinshipEngine.withPrefix(base, i), lang));
            if (distract.length >= 2) break;
          }
          distract.add(_text(base, lang));
        }
        final same = kinTermList.where((t) => t.category == base.category && t.key != 'self').toList()..shuffle(rng);
        final others = kinTermList.where((t) => t.key != 'self').toList()..shuffle(rng);
        for (final t in [...same, ...others]) {
          if (distract.length >= 3) break;
          final v = _text(t, lang);
          if (v != answer && v != noTerm) distract.add(v);
        }
        distract.remove(answer);
        final options = [answer, ...distract.take(3)]..shuffle(rng);
        return Question(target: r.chain.last, resolved: r, term: term, answer: answer, options: options);
      }(),
  ];
}

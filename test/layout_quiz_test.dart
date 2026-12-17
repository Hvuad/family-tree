import 'dart:math';

import 'package:family_tree/data/sample_family.dart';
import 'package:family_tree/game/quiz.dart';
import 'package:family_tree/kinship/terms.dart';
import 'package:family_tree/models/family.dart';
import 'package:family_tree/models/person.dart';
import 'package:family_tree/state/app_state.dart';
import 'package:family_tree/ui/screens/glossary_screen.dart';
import 'package:family_tree/ui/tree_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('tree layout', () {
    final f = buildSampleFamily();
    final l = layoutFamily(f, rootId: f.meId);

    test('every person has a position inside the canvas', () {
      expect(l.pos.length, f.people.length);
      for (final p in l.pos.values) {
        expect(p.dx, inInclusiveRange(0, l.size.width));
        expect(p.dy, inInclusiveRange(0, l.size.height));
      }
    });

    test('no two cards overlap in a row', () {
      final rows = <double, List<double>>{};
      for (final p in l.pos.values) {
        rows.putIfAbsent(p.dy, () => []).add(p.dx);
      }
      for (final xs in rows.values) {
        xs.sort();
        for (var i = 1; i < xs.length; i++) {
          expect(xs[i] - xs[i - 1], greaterThanOrEqualTo(TreeLayout.nodeW + TreeLayout.coupleGap - .01));
        }
      }
    });

    test('parents are one row above their children', () {
      for (final p in f.people.values) {
        for (final par in f.parents(p)) {
          expect(l.pos[par.id]!.dy, closeTo(l.pos[p.id]!.dy - TreeLayout.rowH, .01));
        }
      }
    });

    test('every couple sits side by side; single couples husband-left', () {
      for (final p in f.people.values) {
        for (final s in f.spouses(p)) {
          expect(l.pos[p.id]!.dy, l.pos[s.id]!.dy);
          expect((l.pos[s.id]!.dx - l.pos[p.id]!.dx).abs(), closeTo(TreeLayout.nodeW + TreeLayout.coupleGap, .01));
          if (p.isMale && p.spouseIds.length == 1 && s.spouseIds.length == 1) {
            expect(l.pos[s.id]!.dx, greaterThan(l.pos[p.id]!.dx));
          }
        }
      }
    });

    test('a man with two wives sits between them', () {
      final gpa = f.people.values.firstWhere((p) => p.name == 'เฮง');
      final [w1, w2] = f.spouses(gpa);
      final x = l.pos[gpa.id]!.dx;
      expect((l.pos[w1.id]!.dx - x).sign, isNot((l.pos[w2.id]!.dx - x).sign));
    });

    test('edges cover every parent link and couple', () {
      final childEdges = l.edges.where((e) => !e.spouse).map((e) => e.child).toSet();
      for (final p in f.people.values) {
        if (f.parents(p).isNotEmpty) expect(childEdges, contains(p.id));
      }
      final couples = l.edges.where((e) => e.spouse).length;
      final links = f.people.values.fold<int>(0, (n, p) => n + p.spouseIds.length);
      expect(couples, links ~/ 2);
      expect(l.edges.map((e) => e.key).toSet().length, l.edges.length);
    });

    test('empty family and disconnected people', () {
      expect(layoutFamily(Family()).pos, isEmpty);
    });

    test('compact metrics give a much smaller layout with the same shape', () {
      final f = buildSampleFamily();
      final big = layoutFamily(f, rootId: f.meId);
      final small = layoutFamily(f, rootId: f.meId, m: NodeMetrics.compact);
      expect(small.metrics, NodeMetrics.compact);
      expect(small.size.width, lessThan(big.size.width * .55));
      expect(small.size.height, lessThan(big.size.height * .55));
      expect(small.edges.length, big.edges.length);
      // Same left-to-right order in every row.
      int rank(TreeLayout l, String id) => l.pos.values.where((o) => (o.dy - l.pos[id]!.dy).abs() < 1 && o.dx < l.pos[id]!.dx).length;
      for (final id in f.people.keys) {
        expect(rank(small, id), rank(big, id), reason: id);
      }
      final g = Family()..add('a', Gender.male)..add('b', Gender.female);
      final lg = layoutFamily(g);
      expect(lg.pos.length, 2);
    });
  });

  group('quiz', () {
    final f = buildSampleFamily();

    test('each level has eligible people in the sample family', () {
      for (var lv = 0; lv < levelCount; lv++) {
        expect(eligible(f, lv).length, greaterThanOrEqualTo(4), reason: 'level $lv');
      }
    });

    test('levels contain the right categories', () {
      expect(eligible(f, 1).every((r) => kinTerms[r.baseKey]!.category == KinCategory.paternal), isTrue);
      expect(eligible(f, 2).every((r) => kinTerms[r.baseKey]!.category == KinCategory.maternal), isTrue);
      expect(eligible(f, 4).every((r) => r.rank != null), isTrue);
    });

    for (final lang in [TermLang.thai, TermLang.teochew, TermLang.hainan]) {
      test('questions are well formed in ${lang.name}', () {
        for (var lv = 0; lv < levelCount; lv++) {
          final qs = buildQuiz(f, lv, lang, rng: Random(lv));
          expect(qs.length, questionsPerLevel);
          for (final q in qs) {
            expect(q.options, contains(q.answer));
            expect(q.options.toSet().length, q.options.length, reason: 'unique options');
            expect(q.options.length, inInclusiveRange(2, 4));
          }
          for (var i = 1; i < qs.length; i++) {
            expect(qs[i].target.id == qs[i - 1].target.id, isFalse, reason: 'no repeats in a row');
          }
        }
      });
    }

    test('birth-order level asks for the prefixed term', () {
      final qs = buildQuiz(f, 4, TermLang.teochew, rng: Random(1));
      for (final q in qs) {
        expect(orderTeochew.any(q.answer.startsWith), isTrue, reason: q.answer);
      }
    });

    test('same seed gives the same quiz', () {
      final a = buildQuiz(f, 0, TermLang.thai, rng: Random(42)).map((q) => q.answer).toList();
      final b = buildQuiz(f, 0, TermLang.thai, rng: Random(42)).map((q) => q.answer).toList();
      expect(a, b);
    });

    test('no eligible people gives an empty quiz', () {
      final g = Family()..add('alone', Gender.male);
      expect(buildQuiz(g, 0, TermLang.thai), isEmpty);
      expect(buildQuiz(Family(), 0, TermLang.thai), isEmpty);
    });
  });

  group('glossary filter', () {
    test('empty query lists every term except self', () {
      expect(filterTerms('').length, kinTermList.length - 1);
    });
    test('searches Thai, Chinese, Teochew and English', () {
      expect(filterTerms('อาแปะ').map((t) => t.key), contains('F.eB'));
      expect(filterTerms('阿舅').map((t) => t.key), containsAll(['M.eB', 'M.yB']));
      expect(filterTerms('father\'s elder brother').map((t) => t.key), contains('F.eB'));
      expect(filterTerms('zzzz'), isEmpty);
    });
  });
}

import 'dart:collection';

import '../models/family.dart';
import '../models/person.dart';
import 'terms.dart';

/// One hop from a person to a relative. Sibling steps say whether the
/// relative is elder (e) or younger (y) than the person before them.
enum Step { F, M, H, W, S, D, eB, yB, eZ, yZ }

const _stepThai = {
  Step.F: 'พ่อ',
  Step.M: 'แม่',
  Step.H: 'สามี',
  Step.W: 'ภรรยา',
  Step.S: 'ลูกชาย',
  Step.D: 'ลูกสาว',
  Step.eB: 'พี่ชาย',
  Step.yB: 'น้องชาย',
  Step.eZ: 'พี่สาว',
  Step.yZ: 'น้องสาว',
};

const _stepEnglish = {
  Step.F: 'father',
  Step.M: 'mother',
  Step.H: 'husband',
  Step.W: 'wife',
  Step.S: 'son',
  Step.D: 'daughter',
  Step.eB: 'elder brother',
  Step.yB: 'younger brother',
  Step.eZ: 'elder sister',
  Step.yZ: 'younger sister',
};

bool _isParent(Step s) => s == Step.F || s == Step.M;
bool _isChild(Step s) => s == Step.S || s == Step.D;
bool _isSpouse(Step s) => s == Step.H || s == Step.W;
bool _isSibling(Step s) =>
    s == Step.eB || s == Step.yB || s == Step.eZ || s == Step.yZ;
bool _isBrother(Step s) => s == Step.eB || s == Step.yB;

enum Side { self, paternal, maternal, spouse, descendant, sibling, other }

class Resolved {
  Resolved({
    required this.term,
    required this.baseKey,
    required this.steps,
    required this.chain,
    required this.side,
    this.rank,
  });

  /// The term, with a birth-order prefix applied when one fits.
  final KinTerm term;

  /// Key in [kinTerms] (without prefix), or 'fallback'.
  final String baseKey;
  final List<Step> steps;

  /// People along the path, starting with "me".
  final List<Person> chain;
  final Side side;

  /// 0-based birth rank inside the sibling group, when a prefix was applied.
  final int? rank;

  /// English description of the path, e.g. "Father's elder brother".
  String get relationEn => KinshipEngine.describeEn(steps);

  /// English name of the term, e.g. "Father's elder brother (eldest)".
  String get english {
    final base = kinTermEnglish[baseKey] ?? relationEn;
    return rank == null ? base : '$base (${orderEnglish[rank!]})';
  }

  bool get isFallback => term.fallback;
}

class KinshipEngine {
  KinshipEngine(this.family);
  final Family family;

  /// Shortest path from [from] to [to], preferring blood links.
  List<(Step, Person)>? path(Person from, Person to) {
    if (from.id == to.id) return const [];
    final prev = <String, (String, Step)>{};
    final seen = {from.id};
    final queue = Queue<Person>()..add(from);
    while (queue.isNotEmpty) {
      final cur = queue.removeFirst();
      for (final (step, next) in _neighbours(cur)) {
        if (!seen.add(next.id)) continue;
        prev[next.id] = (cur.id, step);
        if (next.id == to.id) {
          final out = <(Step, Person)>[];
          var id = to.id;
          while (id != from.id) {
            final (p, s) = prev[id]!;
            out.add((s, family[id]!));
            id = p;
          }
          return out.reversed.toList();
        }
        queue.add(next);
      }
    }
    return null;
  }

  Iterable<(Step, Person)> _neighbours(Person p) sync* {
    final f = family.father(p);
    if (f != null) yield (Step.F, f);
    final m = family.mother(p);
    if (m != null) yield (Step.M, m);
    for (final s in family.siblings(p)) {
      final older = family.isOlder(s, p);
      yield (
        s.isMale
            ? (older ? Step.eB : Step.yB)
            : (older ? Step.eZ : Step.yZ),
        s
      );
    }
    for (final c in family.children(p)) {
      yield (c.isMale ? Step.S : Step.D, c);
    }
    for (final sp in family.spouses(p)) {
      yield (sp.isMale ? Step.H : Step.W, sp);
    }
  }

  /// What [me] calls [target]. Null when they are not connected.
  Resolved? resolve(Person me, Person target) {
    final hops = path(me, target);
    if (hops == null) return null;
    final steps = [for (final h in hops) h.$1];
    final chain = [me, for (final h in hops) h.$2];
    final key = keyFor(steps, me, target);
    final base = key == null ? null : kinTerms[key];
    final relation = describe(steps);
    final side = _side(steps);

    if (base == null) {
      return Resolved(
        term: KinTerm(
          key: 'fallback',
          category: KinCategory.inlaw,
          relation: relation,
          thai: relation,
          hanzi: '—',
          teochew: '—',
          hainan: '—',
          fallback: true,
        ),
        baseKey: 'fallback',
        steps: steps,
        chain: chain,
        side: side,
      );
    }

    final rank = _rank(steps, chain);
    final term = rank == null ? base : withPrefix(base, rank);
    return Resolved(
      term: term.copyWith(relation: relation),
      baseKey: base.key,
      steps: steps,
      chain: chain,
      side: side,
      rank: rank,
    );
  }

  /// Maps a path to a key in [kinTerms]. Returns null when there is none.
  String? keyFor(List<Step> s, Person me, Person target) {
    final n = s.length;
    if (n == 0) return 'self';
    if (s.every(_isParent)) {
      if (n <= 2) return s.map((e) => e.name).join('.');
      if (n == 3) return s.last == Step.F ? 'GGF' : 'GGM';
      return n == 4 ? 'GGGP' : null;
    }
    if (s.every(_isChild)) {
      return switch (n) { 1 => s[0].name, 2 => 'GC', 3 => 'GGC', _ => null };
    }
    if (n == 1) return s[0].name; // sibling or spouse
    if (n == 2) {
      final (a, b) = (s[0], s[1]);
      if (_isSibling(a) && _isSpouse(b)) return '${a.name}.${b.name}';
      if (_isSibling(a) && _isChild(b)) return _isBrother(a) ? 'B.C' : 'Z.C';
      if (_isParent(a) && _isSibling(b)) return '${a.name}.${b.name}';
      if (_isSpouse(a) && _isParent(b)) return '${a.name}.${b.name}';
      if (_isSpouse(a) && _isSibling(b)) return '${a.name}.${b.name}'; // H.eB, W.yZ…
      if (_isChild(a) && _isSpouse(b)) return '${a.name}.${b.name}';
      // Another spouse of a parent (the real parent is reached directly).
      if (a == Step.F && b == Step.W) return 'F.W';
      if (a == Step.M && b == Step.H) return 'M.H';
      // A spouse's child who is not mine (also reached as my child's
      // half-sibling; my own children are always reached directly).
      if (_isSpouse(a) && _isChild(b)) return 'SC';
      if (_isChild(a) && _isSibling(b)) return 'SC';
      return null;
    }
    if (n == 3) {
      final (a, b, c) = (s[0], s[1], s[2]);
      if (_isParent(a) && _isSibling(b) && _isSpouse(c)) {
        return '${a.name}.${b.name}.${c.name}';
      }
      if (_isParent(a) && _isSibling(b) && _isChild(c)) {
        final tang = a == Step.F && _isBrother(b);
        final older = family.isOlder(target, me);
        final rel = target.isMale
            ? (older ? 'eB' : 'yB')
            : (older ? 'eZ' : 'yZ');
        return 'cousin.${tang ? 'tang' : 'biao'}.$rel';
      }
      if (_isSibling(a) && _isChild(b) && _isChild(c)) return 'GC';
      // Grandparents' siblings.
      if (_isParent(a) && _isParent(b) && _isSibling(c)) {
        final gp = '${a.name}.${b.name}';
        if (gp == 'F.F') return _isBrother(c) ? 'F.F.${c.name}' : 'F.F.Z';
        return '$gp.${_isBrother(c) ? 'B' : 'Z'}';
      }
    }
    return null;
  }

  /// "Father's elder brother" for [F, eB].
  static String describeEn(List<Step> steps) {
    if (steps.isEmpty) return 'Me';
    final t = steps.map((s) => _stepEnglish[s]!).join("'s ");
    return t[0].toUpperCase() + t.substring(1);
  }

  /// "พี่ชายของพ่อ" for [F, eB].
  static String describe(List<Step> steps) {
    if (steps.isEmpty) return 'ตัวเอง';
    return steps.reversed.map((s) => _stepThai[s]).join('ของ');
  }

  Side _side(List<Step> s) {
    if (s.isEmpty) return Side.self;
    return switch (s.first) {
      Step.F => Side.paternal,
      Step.M => Side.maternal,
      Step.H || Step.W => Side.spouse,
      Step.S || Step.D => Side.descendant,
      _ => Side.sibling,
    };
  }

  /// Birth rank among the relevant same-gender sibling group, when the
  /// group has at least two people (otherwise no prefix is used).
  int? _rank(List<Step> s, List<Person> chain) {
    // The person whose rank counts: the sibling in the path.
    int idx;
    if (s.length >= 2 && _isParent(s[0]) && _isSibling(s[1])) {
      if (s.length == 3 && !_isSpouse(s[2])) return null;
      idx = 2; // chain[2] = the parent's sibling
    } else if (s.isNotEmpty && (s[0] == Step.eB || s[0] == Step.eZ)) {
      if (s.length == 2 && !_isSpouse(s[1])) return null;
      if (s.length > 2) return null;
      idx = 1;
    } else {
      return null;
    }
    final who = chain[idx];
    final anchor = chain[idx - 1]; // the parent, or me
    final group = [
      ...family.siblings(anchor).where((p) => p.gender == who.gender),
      if (anchor.gender == who.gender) anchor,
    ]..sort(Family.compareAge);
    if (group.length < 2) return null;
    final r = group.indexWhere((p) => p.id == who.id);
    return r < 0 || r >= orderHanzi.length ? null : r;
  }

  static KinTerm withPrefix(KinTerm t, int rank) {
    String first(String v) => v.split(' / ').first.trim();
    String strip(String v, String pre) =>
        v.startsWith(pre) && v.length > pre.length ? v.substring(pre.length) : v;
    String pre(List<String> order, String v, String a) => v == noTerm ? v : order[rank] + strip(first(v), a);
    return t.copyWith(
      thai: '${t.thai} ${orderThai[rank]}',
      hanzi: pre(orderHanzi, t.hanzi, '阿'),
      teochew: pre(orderTeochew, t.teochew, 'อา'),
      hainan: pre(orderHainan, t.hainan, 'อา'),
      prefixed: true,
    );
  }
}

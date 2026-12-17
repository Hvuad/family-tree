import 'dart:collection';
import 'dart:math';
import 'dart:ui';

import '../models/family.dart';
import '../models/person.dart';

class TreeEdge {
  const TreeEdge(this.parents, this.child, {this.spouse = false});

  /// One or two parent ids; for spouse links, the two spouses.
  final List<String> parents;
  final String child;
  final bool spouse;

  String get key => '${spouse ? 'S' : 'P'}:${parents.join('+')}>$child';
}

/// Node size and spacing for a layout.
class NodeMetrics {
  const NodeMetrics({
    required this.nodeW,
    required this.nodeH,
    required this.rowH,
    required this.gap,
    required this.coupleGap,
    required this.margin,
    required this.avatar,
    required this.avatarTop,
  });
  final double nodeW, nodeH, rowH, gap, coupleGap, margin;

  /// Avatar diameter, and the distance from the node's top to its centre.
  final double avatar, avatarTop;

  /// Avatar centre, relative to the node centre.
  double get avatarDy => -nodeH / 2 + avatarTop;

  static const normal = NodeMetrics(
    nodeW: TreeLayout.nodeW,
    nodeH: TreeLayout.nodeH,
    rowH: TreeLayout.rowH,
    gap: TreeLayout.gap,
    coupleGap: TreeLayout.coupleGap,
    margin: TreeLayout.margin,
    avatar: 84,
    avatarTop: 18 + 42,
  );

  /// Small nodes so a big family fits on one screen.
  static const compact = NodeMetrics(
    nodeW: 66,
    nodeH: 84,
    rowH: 108,
    gap: 6,
    coupleGap: 3,
    margin: 40,
    avatar: 36,
    avatarTop: 2 + 18,
  );
}

class TreeLayout {
  TreeLayout(this.pos, this.size, this.edges, this.generation, [this.metrics = NodeMetrics.normal]);
  final NodeMetrics metrics;
  final Map<String, Offset> pos;
  final Size size;
  final List<TreeEdge> edges;
  final Map<String, int> generation;

  static const nodeW = 150.0;
  static const nodeH = 206.0;
  static const rowH = 262.0;
  static const gap = 34.0;
  static const coupleGap = 14.0;
  static const margin = 140.0;
}

/// Lays out a family in generation rows centred on [rootId].
/// Couples sit side by side and children sit under their parents.
TreeLayout layoutFamily(Family f, {String? rootId, NodeMetrics m = NodeMetrics.normal}) {
  if (f.people.isEmpty) return TreeLayout({}, Size.zero, [], {}, m);

  // 1. Generations by BFS.
  final gen = <String, int>{};
  final order = <String>[];
  void bfs(String start, int g0) {
    final q = Queue<String>()..add(start);
    gen[start] = g0;
    while (q.isNotEmpty) {
      final id = q.removeFirst();
      order.add(id);
      final p = f.people[id]!;
      final g = gen[id]!;
      void visit(Person? o, int og) {
        if (o == null || gen.containsKey(o.id)) return;
        gen[o.id] = og;
        q.add(o.id);
      }

      visit(f.father(p), g - 1);
      visit(f.mother(p), g - 1);
      for (final sp in f.spouses(p)) {
        visit(sp, g);
      }
      for (final s in f.siblings(p)) {
        visit(s, g);
      }
      for (final c in f.children(p)) {
        visit(c, g + 1);
      }
    }
  }

  final root = rootId != null && f.people.containsKey(rootId) ? rootId : f.people.keys.first;
  bfs(root, 0);
  for (final id in f.people.keys) {
    if (!gen.containsKey(id)) bfs(id, 0);
  }

  // 2. Units per generation: a person with every spouse (and spouses'
  // other spouses) side by side, each couple next to each other.
  final rows = SplayTreeMap<int, List<List<String>>>();
  final placed = <String>{};
  for (final id in order) {
    if (placed.contains(id)) continue;
    final g = gen[id]!;
    // Everyone linked by marriage in this generation.
    final group = <String>[id];
    for (var i = 0; i < group.length; i++) {
      for (final sp in f.spouses(f.people[group[i]]!)) {
        if (gen[sp.id] == g && !group.contains(sp.id) && !placed.contains(sp.id)) group.add(sp.id);
      }
    }
    final unit = _arrangeCouples(f, group);
    placed.addAll(unit);
    rows.putIfAbsent(g, () => []).add(unit);
  }

  final x = <String, double>{};
  double unitWidth(List<String> u) => u.length * m.nodeW + (u.length - 1) * m.coupleGap;

  void place(List<List<String>> units, List<double> desired) {
    // Keep order, honour minimum spacing, stay close to desired centres.
    final n = units.length;
    final left = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      left[i] = desired[i] - unitWidth(units[i]) / 2;
      if (i > 0) left[i] = max(left[i], left[i - 1] + unitWidth(units[i - 1]) + m.gap);
    }
    // Shift back so the block is centred on the desired centres.
    final avgDesired = desired.reduce((a, b) => a + b) / n;
    final avgActual = List.generate(n, (i) => left[i] + unitWidth(units[i]) / 2).reduce((a, b) => a + b) / n;
    final shift = avgDesired - avgActual;
    for (var i = 0; i < n; i++) {
      var cx = left[i] + shift;
      for (final id in units[i]) {
        x[id] = cx + m.nodeW / 2;
        cx += m.nodeW + m.coupleGap;
      }
    }
  }

  // Initial placement: by order.
  for (final units in rows.values) {
    var cx = 0.0;
    final desired = <double>[];
    for (final u in units) {
      desired.add(cx + unitWidth(u) / 2);
      cx += unitWidth(u) + m.gap;
    }
    place(units, desired);
  }

  double? bary(List<String> unit, bool down) {
    final xs = <double>[];
    for (final id in unit) {
      final p = f.people[id]!;
      final rel = down ? f.parents(p) : f.children(p);
      for (final r in rel) {
        if (x.containsKey(r.id) && gen[r.id] == gen[id]! + (down ? -1 : 1)) xs.add(x[r.id]!);
      }
    }
    if (xs.isEmpty) return null;
    return xs.reduce((a, b) => a + b) / xs.length;
  }

  final gens = rows.keys.toList();
  for (var iter = 0; iter < 6; iter++) {
    final down = iter.isEven;
    for (final g in down ? gens : gens.reversed) {
      final units = rows[g]!;
      double centre(List<String> u) => u.map((id) => x[id]!).reduce((a, b) => a + b) / u.length;
      final scored = [
        for (final u in units) (u, bary(u, down) ?? bary(u, !down) ?? centre(u)),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      rows[g] = [for (final s in scored) s.$1];
      place(rows[g]!, [for (final s in scored) s.$2]);
    }
  }

  // 3. Normalise.
  final minX = x.values.reduce(min) - m.nodeW / 2;
  final maxX = x.values.reduce(max) + m.nodeW / 2;
  final minG = gens.first;
  final pos = <String, Offset>{
    for (final id in f.people.keys)
      id: Offset(
        x[id]! - minX + m.margin,
        (gen[id]! - minG) * m.rowH + m.margin + m.nodeH / 2,
      ),
  };
  final size = Size(
    maxX - minX + m.margin * 2,
    (gens.last - minG) * m.rowH + m.nodeH + m.margin * 2,
  );

  // 4. Edges.
  final edges = <TreeEdge>[];
  final seenCouples = <String>{};
  for (final p in f.people.values) {
    for (final sp in f.spouses(p)) {
      final k = ([p.id, sp.id]..sort()).join();
      if (seenCouples.add(k)) edges.add(TreeEdge([p.id], sp.id, spouse: true));
    }
    final ps = f.parents(p);
    if (ps.isEmpty) continue;
    if (ps.length == 2 && f.married(ps[0], ps[1])) {
      edges.add(TreeEdge([ps[0].id, ps[1].id], p.id));
    } else {
      for (final par in ps) {
        edges.add(TreeEdge([par.id], p.id));
      }
    }
  }
  return TreeLayout(pos, size, edges, gen, m);
}

/// Orders a marriage group so every couple sits side by side: the person
/// with the most spouses in the middle, the first spouse on one side and
/// the others on the other side. A simple couple puts the husband left.
List<String> _arrangeCouples(Family f, List<String> group) {
  if (group.length == 1) return group;
  if (group.length == 2) {
    final a = f.people[group[0]]!;
    return a.isMale ? group : group.reversed.toList();
  }
  final inGroup = group.toSet();
  int count(String id) => f.people[id]!.spouseIds.where(inGroup.contains).length;
  final hub = group.reduce((a, b) => count(b) > count(a) ? b : a);
  final order = <String>[hub];
  final hubSpouses = f.people[hub]!.spouseIds.where(inGroup.contains).toList();
  for (final (i, s) in hubSpouses.indexed) {
    if (i == 0) {
      order.insert(0, s);
    } else {
      order.add(s);
    }
  }
  // Spouses of spouses go on the outer side of their partner.
  for (final id in group) {
    if (order.contains(id)) continue;
    final partner = f.people[id]!.spouseIds.firstWhere(order.contains, orElse: () => order.last);
    if (order.indexOf(partner) == 0) {
      order.insert(0, id);
    } else {
      order.add(id);
    }
  }
  return order;
}

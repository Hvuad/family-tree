import 'dart:math';

import 'person.dart';

/// A family: people linked by father/mother/spouse. Siblings and children
/// are derived from those links.
class Family {
  Family({Map<String, Person>? people, this.meId}) : people = people ?? {};

  final Map<String, Person> people;
  String? meId;
  int _seq = 0;

  Person? get me => meId == null ? null : people[meId];
  Person? operator [](String? id) => id == null ? null : people[id];
  bool get isEmpty => people.isEmpty;

  static final _rng = Random();
  static String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rng.nextInt(1 << 20).toRadixString(36)}';

  int _nextSeq() {
    for (final p in people.values) {
      if (p.seq >= _seq) _seq = p.seq + 1;
    }
    return _seq++;
  }

  Person add(String name, Gender gender, {int? birthYear, String? id, String fullName = ''}) {
    final p = Person(
      id: id ?? newId(),
      name: name,
      fullName: fullName,
      gender: gender,
      birthYear: birthYear,
      seq: _nextSeq(),
    );
    people[p.id] = p;
    meId ??= p.id;
    return p;
  }

  // ---------- derived relations ----------

  Person? father(Person p) => this[p.fatherId];
  Person? mother(Person p) => this[p.motherId];
  /// The first (main) spouse.
  Person? spouse(Person p) => this[p.spouseId];

  /// Every spouse, in the order they were added.
  List<Person> spouses(Person p) => p.spouseIds.map((id) => people[id]).whereType<Person>().toList();

  bool married(Person a, Person b) => a.spouseIds.contains(b.id);

  List<Person> parents(Person p) =>
      [father(p), mother(p)].whereType<Person>().toList();

  List<Person> children(Person p) => people.values
      .where((c) => c.fatherId == p.id || c.motherId == p.id)
      .toList()
    ..sort(compareAge);

  List<Person> siblings(Person p) {
    final out = <Person>[];
    for (final o in people.values) {
      if (o.id == p.id) continue;
      final shareFather = p.fatherId != null && o.fatherId == p.fatherId;
      final shareMother = p.motherId != null && o.motherId == p.motherId;
      if (shareFather || shareMother) out.add(o);
    }
    out.sort(compareAge);
    return out;
  }

  /// Negative when [a] is older than [b].
  static int compareAge(Person a, Person b) {
    if (a.birthYear != null &&
        b.birthYear != null &&
        a.birthYear != b.birthYear) {
      return a.birthYear!.compareTo(b.birthYear!);
    }
    return a.seq.compareTo(b.seq);
  }

  bool isOlder(Person a, Person b) => compareAge(a, b) < 0;

  // ---------- editing helpers ----------

  Person addFather(Person child, String name, {int? birthYear, String fullName = ''}) {
    final f = add(name, Gender.male, birthYear: birthYear, fullName: fullName);
    child.fatherId = f.id;
    final m = mother(child);
    if (m != null && m.spouseIds.isEmpty) _marry(f, m);
    return f;
  }

  Person addMother(Person child, String name, {int? birthYear, String fullName = ''}) {
    final m = add(name, Gender.female, birthYear: birthYear, fullName: fullName);
    child.motherId = m.id;
    final f = father(child);
    if (f != null && f.spouseIds.isEmpty) _marry(f, m);
    return m;
  }

  Person addSpouse(Person p, String name, {int? birthYear, String fullName = ''}) {
    final s = add(name, p.isMale ? Gender.female : Gender.male,
        birthYear: birthYear, fullName: fullName);
    final first = p.spouseIds.isEmpty;
    _marry(p, s);
    // A first spouse becomes the other parent of children who are missing one.
    if (first) {
      for (final c in children(p)) {
        if (s.isMale) {
          c.fatherId ??= s.id;
        } else {
          c.motherId ??= s.id;
        }
      }
    }
    return s;
  }

  /// Adds a child of [p]. The other parent is [otherParentId] when given
  /// (one of p's spouses), else p's first spouse.
  Person addChild(Person p, String name, Gender g, {int? birthYear, String fullName = '', String? otherParentId}) {
    final other = otherParentId ?? p.spouseId;
    final c = add(name, g, birthYear: birthYear, fullName: fullName);
    if (p.isMale) {
      c.fatherId = p.id;
      c.motherId = other;
    } else {
      c.motherId = p.id;
      c.fatherId = other;
    }
    return c;
  }

  /// Siblings need a shared parent: create placeholder parents if missing.
  Person addSibling(Person p, String name, Gender g, {int? birthYear, String fullName = ''}) {
    if (p.fatherId == null && p.motherId == null) {
      addFather(p, 'พ่อของ${p.displayName}');
      addMother(p, 'แม่ของ${p.displayName}');
    }
    final s = add(name, g, birthYear: birthYear, fullName: fullName);
    s.fatherId = p.fatherId;
    s.motherId = p.motherId;
    return s;
  }

  void _marry(Person a, Person b) {
    if (!a.spouseIds.contains(b.id)) a.spouseIds.add(b.id);
    if (!b.spouseIds.contains(a.id)) b.spouseIds.add(a.id);
  }

  /// Links two existing people as spouses.
  void marry(Person a, Person b) => _marry(a, b);

  void remove(String id) {
    final p = people.remove(id);
    if (p == null) return;
    for (final o in people.values) {
      if (o.fatherId == id) o.fatherId = null;
      if (o.motherId == id) o.motherId = null;
      o.spouseIds.remove(id);
    }
    if (meId == id) meId = people.isEmpty ? null : people.keys.first;
  }

  // ---------- persistence ----------

  Map<String, dynamic> toJson() => {
        'version': 1,
        'meId': meId,
        'people': people.values.map((p) => p.toJson()).toList(),
      };

  factory Family.fromJson(Map<String, dynamic> j) {
    final f = Family(meId: j['meId'] as String?);
    for (final pj in (j['people'] as List? ?? const [])) {
      final p = Person.fromJson(Map<String, dynamic>.from(pj as Map));
      f.people[p.id] = p;
    }
    if (f.meId != null && !f.people.containsKey(f.meId)) {
      f.meId = f.people.isEmpty ? null : f.people.keys.first;
    }
    return f;
  }
}

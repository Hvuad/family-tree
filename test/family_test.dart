import 'dart:typed_data';

import 'package:family_tree/models/family.dart';
import 'package:family_tree/models/person.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Family editing', () {
    test('first person added becomes me', () {
      final f = Family();
      final a = f.add('A', Gender.male);
      f.add('B', Gender.female);
      expect(f.meId, a.id);
      expect(f.me, a);
    });

    test('addFather/addMother link the parents as spouses', () {
      final f = Family();
      final me = f.add('me', Gender.male);
      final dad = f.addFather(me, 'dad');
      final mom = f.addMother(me, 'mom');
      expect(me.fatherId, dad.id);
      expect(me.motherId, mom.id);
      expect(dad.spouseId, mom.id);
      expect(mom.spouseId, dad.id);
      expect(dad.gender, Gender.male);
      expect(mom.gender, Gender.female);
    });

    test('addSpouse picks the opposite gender and adopts children', () {
      final f = Family();
      final me = f.add('me', Gender.female);
      final kid = f.addChild(me, 'kid', Gender.male);
      expect(kid.motherId, me.id);
      expect(kid.fatherId, isNull);
      final h = f.addSpouse(me, 'husband');
      expect(h.gender, Gender.male);
      expect(kid.fatherId, h.id);
    });

    test('addChild uses the spouse as the other parent', () {
      final f = Family();
      final me = f.add('me', Gender.male);
      final w = f.addSpouse(me, 'wife');
      final c = f.addChild(me, 'c', Gender.female);
      expect(c.fatherId, me.id);
      expect(c.motherId, w.id);
      expect(f.children(me), [c]);
      expect(f.children(w), [c]);
    });

    test('addSibling creates placeholder parents when missing', () {
      final f = Family();
      final me = f.add('ต้น', Gender.male);
      final sis = f.addSibling(me, 'sis', Gender.female);
      expect(me.fatherId, isNotNull);
      expect(me.motherId, isNotNull);
      expect(sis.fatherId, me.fatherId);
      expect(f.father(me)!.name, 'พ่อของต้น');
      expect(f.siblings(me), [sis]);
      expect(f.siblings(sis), [me]);
      expect(f.people.length, 4);
    });

    test('half siblings share one parent', () {
      final f = Family();
      final me = f.add('me', Gender.male);
      final dad = f.addFather(me, 'dad');
      final half = f.add('half', Gender.female)..fatherId = dad.id;
      expect(f.siblings(me), [half]);
    });

    test('siblings and children are sorted oldest first', () {
      final f = Family();
      final p = f.add('p', Gender.male);
      final c1 = f.addChild(p, 'young', Gender.male, birthYear: 2010);
      final c2 = f.addChild(p, 'old', Gender.male, birthYear: 2000);
      final c3 = f.addChild(p, 'unknown', Gender.female);
      expect(f.children(p).take(2), [c2, c1]);
      expect(f.children(p), contains(c3));
    });

    test('compareAge uses birth year, then creation order', () {
      final f = Family();
      final a = f.add('a', Gender.male, birthYear: 1990);
      final b = f.add('b', Gender.male, birthYear: 1980);
      final c = f.add('c', Gender.male);
      final d = f.add('d', Gender.male);
      expect(f.isOlder(b, a), isTrue);
      expect(f.isOlder(a, b), isFalse);
      expect(f.isOlder(c, d), isTrue, reason: 'created first counts as older');
    });

    test('remove clears links and moves me', () {
      final f = Family();
      final me = f.add('me', Gender.male);
      final dad = f.addFather(me, 'dad');
      final mom = f.addMother(me, 'mom');
      f.remove(dad.id);
      expect(me.fatherId, isNull);
      expect(mom.spouseId, isNull);
      f.remove(me.id);
      expect(f.meId, mom.id);
      f.remove(mom.id);
      expect(f.meId, isNull);
      expect(f.isEmpty, isTrue);
    });

    test('ids are unique', () {
      final ids = {for (var i = 0; i < 500; i++) Family.newId()};
      expect(ids.length, 500);
    });
  });

  group('multiple spouses', () {
    test('a person can have several spouses', () {
      final f = Family();
      final me = f.add('me', Gender.male);
      final w1 = f.addSpouse(me, 'w1');
      final w2 = f.addSpouse(me, 'w2');
      expect(f.spouses(me), [w1, w2]);
      expect(f.spouse(me), w1, reason: 'first spouse is the main one');
      expect(f.spouses(w2), [me]);
      expect(f.married(me, w2), isTrue);
      expect(f.married(w1, w2), isFalse);
    });

    test('children go to the first spouse unless another is chosen', () {
      final f = Family();
      final me = f.add('me', Gender.male);
      final w1 = f.addSpouse(me, 'w1');
      final w2 = f.addSpouse(me, 'w2');
      final a = f.addChild(me, 'a', Gender.male);
      final b = f.addChild(me, 'b', Gender.female, otherParentId: w2.id);
      expect(a.motherId, w1.id);
      expect(b.motherId, w2.id);
      expect(f.children(w2), [b]);
      expect(f.siblings(a), [b], reason: 'half siblings through me');
    });

    test('a second spouse does not adopt existing children', () {
      final f = Family();
      final me = f.add('me', Gender.female);
      final kid = f.addChild(me, 'kid', Gender.male);
      final h1 = f.addSpouse(me, 'h1');
      expect(kid.fatherId, h1.id);
      final orphan = f.addChild(me, 'o', Gender.male, otherParentId: null)..fatherId = null;
      f.addSpouse(me, 'h2');
      expect(orphan.fatherId, isNull);
    });

    test('marry links existing people once', () {
      final f = Family();
      final a = f.add('a', Gender.male);
      final b = f.add('b', Gender.female);
      f.marry(a, b);
      f.marry(a, b);
      expect(a.spouseIds, [b.id]);
      expect(b.spouseIds, [a.id]);
    });

    test('removing a spouse keeps the others', () {
      final f = Family();
      final me = f.add('me', Gender.male);
      final w1 = f.addSpouse(me, 'w1');
      final w2 = f.addSpouse(me, 'w2');
      f.remove(w1.id);
      expect(f.spouses(me), [w2]);
    });

    test('JSON keeps every spouse and reads old single-spouse saves', () {
      final f = Family();
      final me = f.add('me', Gender.male);
      f.addSpouse(me, 'w1');
      f.addSpouse(me, 'w2');
      final g = Family.fromJson(f.toJson());
      expect(g.spouses(g.me!).map((p) => p.name), ['w1', 'w2']);

      final old = Family.fromJson({
        'meId': 'a',
        'people': [
          {'id': 'a', 'name': 'a', 'gender': 'male', 'spouseId': 'b'},
          {'id': 'b', 'name': 'b', 'gender': 'female', 'spouseId': 'a'},
        ]
      });
      expect(old.spouses(old.me!).single.name, 'b');
    });
  });

  group('birth year', () {
    test('only years the server accepts are kept; half-typed input is unknown', () {
      expect(Person.cleanYear(1994), 1994);
      expect(Person.cleanYear(1000), 1000);
      expect(Person.cleanYear(3000), 3000);
      for (final y in [1, 19, 199, 999, 3001, -5]) {
        expect(Person.cleanYear(y), isNull, reason: '$y');
      }
      expect(Person.cleanYear(null), isNull);
    });

    test('typed input: a year, a Thai Buddhist-era year, or an age', () {
      expect(Person.birthYearFrom('1994', thisYear: 2026), 1994);
      expect(Person.birthYearFrom('2537', thisYear: 2026), 1994, reason: 'พ.ศ. 2537 = ค.ศ. 1994');
      expect(Person.birthYearFrom('2569', thisYear: 2026), 2026);
      expect(Person.birthYearFrom('32', asAge: true, thisYear: 2026), 1994);
      expect(Person.birthYearFrom('0', asAge: true, thisYear: 2026), 2026);
      expect(Person.birthYearFrom('200', asAge: true, thisYear: 2026), isNull);
      expect(Person.birthYearFrom('19', thisYear: 2026), isNull, reason: 'half-typed');
      expect(Person.birthYearFrom('', thisYear: 2026), isNull);
    });

    test('an old save with year 1 loads as unknown, so syncing is not refused', () {
      final f = Family.fromJson({
        'meId': 'a',
        'people': [
          {'id': 'a', 'name': 'xxx', 'gender': 'male', 'birthYear': 1, 'spouseIds': []},
          {'id': 'b', 'name': 'ok', 'gender': 'female', 'birthYear': 1994, 'spouseIds': []},
        ],
      });
      expect(f.people['a']!.birthYear, isNull);
      expect(f.people['b']!.birthYear, 1994);
      expect(f.toJson()['people'], everyElement(predicate<Map>((p) => p['birthYear'] == null || (p['birthYear'] as int) >= 1000)));
    });
  });

  group('age', () {
    test('ageIn counts from the birth year', () {
      final p = Person(id: 'x', name: 'x', gender: Gender.male, birthYear: 1995);
      expect(p.ageIn(2026), 31);
      expect(p.ageIn(1995), 0);
      expect(p.ageIn(1990), isNull, reason: 'not born yet');
      expect(p.ageIn(), DateTime.now().year - 1995);
      expect(Person(id: 'y', name: 'y', gender: Gender.male).ageIn(2026), isNull);
    });
  });

  group('names', () {
    test('displayName prefers the nickname, falls back to the full name', () {
      final f = Family();
      final a = f.add('ต้น', Gender.male, fullName: 'ธนากร ตั้งสกุล');
      final b = f.add('', Gender.male, fullName: 'สมชาย ใจดี');
      final c = f.add('  ', Gender.female);
      expect(a.displayName, 'ต้น');
      expect(b.displayName, 'สมชาย ใจดี');
      expect(c.displayName, '');
    });

    test('every add helper stores the full name', () {
      final f = Family();
      final me = f.add('me', Gender.male, fullName: 'Me Full');
      expect(f.addFather(me, 'd', fullName: 'Dad Full').fullName, 'Dad Full');
      expect(f.addMother(me, 'm', fullName: 'Mom Full').fullName, 'Mom Full');
      expect(f.addSpouse(me, 'w', fullName: 'Wife Full').fullName, 'Wife Full');
      expect(f.addChild(me, 'c', Gender.male, fullName: 'Kid Full').fullName, 'Kid Full');
      expect(f.addSibling(me, 's', Gender.female, fullName: 'Sis Full').fullName, 'Sis Full');
    });

    test('placeholder parents use the display name', () {
      final f = Family();
      final me = f.add('', Gender.male, fullName: 'ธนากร');
      f.addSibling(me, 'b', Gender.male);
      expect(f.father(me)!.name, 'พ่อของธนากร');
    });
  });

  group('JSON', () {
    test('round trip keeps every field', () {
      final f = Family();
      final me = f.add('me', Gender.female, birthYear: 1999, fullName: 'Me Lastname');
      me.photo = Uint8List.fromList([1, 2, 3]);
      me.alive = false;
      final d = f.addFather(me, 'dad', birthYear: 1970);
      final g = Family.fromJson(f.toJson());
      final me2 = g.people[me.id]!;
      expect(g.meId, me.id);
      expect(me2.name, 'me');
      expect(me2.fullName, 'Me Lastname');
      expect(me2.gender, Gender.female);
      expect(me2.birthYear, 1999);
      expect(me2.alive, isFalse);
      expect(me2.photo, [1, 2, 3]);
      expect(me2.fatherId, d.id);
      expect(g.people[d.id]!.birthYear, 1970);
    });

    test('old saves without fullName still load', () {
      final j = {
        'meId': 'a',
        'people': [
          {'id': 'a', 'name': 'old', 'gender': 'male'}
        ]
      };
      final f = Family.fromJson(j);
      expect(f.me!.name, 'old');
      expect(f.me!.fullName, '');
    });

    test('missing meId falls back to a person', () {
      final f = Family()..add('x', Gender.male);
      final j = f.toJson()..['meId'] = 'nope';
      expect(Family.fromJson(j).meId, f.people.keys.first);
    });

    test('new people after load get a fresh seq', () {
      final f = Family()..add('a', Gender.male)..add('b', Gender.male);
      final g = Family.fromJson(f.toJson());
      final c = g.add('c', Gender.male);
      expect(c.seq, greaterThan(g.people.values.where((p) => p != c).map((p) => p.seq).reduce((a, b) => a > b ? a : b)));
    });
  });
}

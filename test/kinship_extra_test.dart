import 'package:family_tree/kinship/engine.dart';
import 'package:family_tree/kinship/terms.dart';
import 'package:family_tree/models/family.dart';
import 'package:family_tree/models/person.dart';
import 'package:flutter_test/flutter_test.dart';

/// Edge cases beyond the sample family.
void main() {
  late Family f;
  late Person me;
  KinshipEngine e() => KinshipEngine(f);
  String key(Person p) => e().resolve(f.me!, p)!.baseKey;

  setUp(() {
    f = Family();
    me = f.add('me', Gender.female, birthYear: 1990);
  });

  test('a woman sees her husband\'s parents as H.F / H.M', () {
    final h = f.addSpouse(me, 'h');
    final hf = f.addFather(h, 'hf');
    final hm = f.addMother(h, 'hm');
    expect(key(h), 'H');
    expect(key(hf), 'H.F');
    expect(key(hm), 'H.M');
    expect(kinTerms['H.F']!.thai, 'พ่อสามี');
  });

  test('daughter\'s husband, sister\'s child, grandchildren', () {
    final d = f.addChild(me, 'd', Gender.female, birthYear: 2015);
    final dh = f.addSpouse(d, 'dh');
    final gc = f.addChild(d, 'gc', Gender.male);
    final ggc = f.addChild(gc, 'ggc', Gender.male);
    final sis = f.addSibling(me, 'sis', Gender.female, birthYear: 1985);
    final niece = f.addChild(sis, 'niece', Gender.female);
    expect(key(d), 'D');
    expect(key(dh), 'D.H');
    expect(key(gc), 'GC');
    expect(key(ggc), 'GGC');
    expect(key(sis), 'eZ');
    expect(key(niece), 'Z.C');
  });

  test('younger brother\'s wife, elder sister\'s husband', () {
    final yb = f.addSibling(me, 'yb', Gender.male, birthYear: 1995);
    final ybw = f.addSpouse(yb, 'ybw');
    final ez = f.addSibling(me, 'ez', Gender.female, birthYear: 1980);
    final ezh = f.addSpouse(ez, 'ezh');
    expect(key(ybw), 'yB.W');
    expect(key(ezh), 'eZ.H');
  });

  test('cousins via father\'s sister are biao, not tang', () {
    final dad = f.addFather(me, 'dad', birthYear: 1960);
    final aunt = f.addSibling(dad, 'aunt', Gender.female, birthYear: 1955);
    final c = f.addChild(aunt, 'c', Gender.male, birthYear: 1985);
    expect(key(c), 'cousin.biao.eB');
  });

  test('maternal cousins younger than me', () {
    final mom = f.addMother(me, 'mom', birthYear: 1962);
    final uncle = f.addSibling(mom, 'uncle', Gender.male, birthYear: 1965);
    final c = f.addChild(uncle, 'c', Gender.male, birthYear: 1999);
    expect(key(c), 'cousin.biao.yB');
  });

  test('maternal grandparents and great-grandparents', () {
    final mom = f.addMother(me, 'mom');
    final mf = f.addFather(mom, 'mf');
    final mm = f.addMother(mom, 'mm');
    final ggp = f.addMother(mm, 'ggp');
    final gggp = f.addFather(ggp, 'gggp');
    expect(key(mf), 'M.F');
    expect(key(mm), 'M.M');
    expect(key(ggp), 'GGM');
    expect(key(gggp), 'GGGP');
    expect(kinTerms['GGGP']!.thai, 'เทียด');
  });

  test('second wife is also W; step-mother and half-brother', () {
    final m = f.add('man', Gender.male);
    f.meId = m.id;
    final w1 = f.addSpouse(m, 'w1');
    final w2 = f.addSpouse(m, 'w2');
    expect(key(w1), 'W');
    expect(key(w2), 'W');

    // From a child of w1: w2 is father's wife (step-mother, described).
    final kid = f.addChild(m, 'kid', Gender.male, birthYear: 2000);
    final half = f.addChild(m, 'half', Gender.male, birthYear: 2005, otherParentId: w2.id);
    final e2 = KinshipEngine(f);
    final step = e2.resolve(kid, w2)!;
    expect(step.baseKey, 'F.W');
    expect(step.term.thai, 'แม่เลี้ยง');
    expect(step.term.teochew, noTerm, reason: 'no source found');
    // From w2, kid is a stepchild.
    expect(e2.resolve(w2, kid)!.baseKey, 'SC');
    expect(e2.resolve(kid, half)!.baseKey, 'yB');
  });

  test('unconnected person resolves to null', () {
    final x = f.add('stranger', Gender.male);
    expect(e().resolve(me, x), isNull);
  });

  test('resolving myself', () {
    final r = e().resolve(me, me)!;
    expect(r.baseKey, 'self');
    expect(r.side, Side.self);
    expect(r.relationEn, 'Me');
  });

  test('sides', () {
    final dad = f.addFather(me, 'dad');
    final mom = f.addMother(me, 'mom');
    final h = f.addSpouse(me, 'h');
    final k = f.addChild(me, 'k', Gender.male);
    final b = f.addSibling(me, 'b', Gender.male);
    expect(e().resolve(me, dad)!.side, Side.paternal);
    expect(e().resolve(me, mom)!.side, Side.maternal);
    expect(e().resolve(me, h)!.side, Side.spouse);
    expect(e().resolve(me, k)!.side, Side.descendant);
    expect(e().resolve(me, b)!.side, Side.sibling);
  });

  test('English descriptions', () {
    expect(KinshipEngine.describeEn([Step.F, Step.eB]), "Father's elder brother");
    expect(KinshipEngine.describeEn([Step.M, Step.yZ, Step.H]), "Mother's younger sister's husband");
    expect(KinshipEngine.describe([Step.M, Step.yZ, Step.H]), 'สามีของน้องสาวของแม่');
  });

  test('english getter adds the birth order', () {
    final dad = f.addFather(me, 'dad', birthYear: 1960);
    final u1 = f.addSibling(dad, 'u1', Gender.male, birthYear: 1950);
    final r = e().resolve(me, u1)!;
    expect(r.rank, 0);
    expect(r.english, "Father's elder brother (eldest)");
  });

  test('my elder brothers get 大 / 二 prefixes', () {
    f.addFather(me, 'dad');
    final b1 = f.addSibling(me, 'b1', Gender.male, birthYear: 1980);
    final b2 = f.addSibling(me, 'b2', Gender.male, birthYear: 1985);
    expect(e().resolve(me, b1)!.term.teochew, 'ตั่วเฮีย');
    expect(e().resolve(me, b1)!.term.hanzi, '大兄');
    expect(e().resolve(me, b2)!.term.teochew, 'หยี่เฮีย');
    expect(e().resolve(me, b2)!.term.thai, 'พี่ชาย คนที่ 2');
  });

  test('withPrefix strips 阿 / อา and takes the first alternative', () {
    final t = KinshipEngine.withPrefix(kinTerms['F']!, 1);
    expect(t.hanzi, '二爸');
    expect(t.teochew, 'หยี่ป๊า');
    expect(t.prefixed, isTrue);
    expect(t.hainanSourced, isFalse, reason: 'prefixed Hainanese is unconfirmed');
    expect(t.teochewSourced, isTrue);
    final t2 = KinshipEngine.withPrefix(kinTerms['F.eZ.H']!, 0);
    expect(t2.hanzi, '大姑丈');
  });

  test('every term has Thai, Chinese characters and an English name', () {
    for (final t in kinTermList) {
      expect(t.thai, isNotEmpty, reason: t.key);
      expect(t.hanzi, isNotEmpty, reason: t.key);
      expect(t.teochew, isNotEmpty, reason: t.key);
      expect(t.hainan, isNotEmpty, reason: t.key);
      expect(kinTermEnglish[t.key], isNotNull, reason: t.key);
    }
    expect(kinTermEnglish.keys.toSet(), kinTerms.keys.toSet());
  });

  test('research-backed readings', () {
    // Teochew (Thai-language sources)
    expect(kinTerms['eZ.H']!.teochew, 'อานึ้ง');
    expect(kinTerms['yZ.H']!.hanzi, '妹婿');
    expect(kinTerms['F.yB.W']!.teochew, 'อาซิ่ม');
    expect(kinTerms['M.eB.W']!.teochew, 'อากิ๋ม');
    expect(kinTerms['GGF']!.teochew, startsWith('โจวกง'));
    // Hainanese: elder uncle/aunt terms are shared by both sides.
    expect(kinTerms['F.eB']!.hainan, kinTerms['M.eB']!.hainan);
    expect(kinTerms['F.eZ']!.hainan, kinTerms['M.eZ']!.hainan);
    expect(kinTerms['F.eB']!.hainanSourced, isTrue);
    // Unsourced readings are flagged; missing ones are "—".
    expect(kinTerms['S']!.teochewSourced, isFalse);
    expect(kinTerms['H.eB']!.teochew, noTerm);
    expect(kinTerms['H.eB']!.teochewSourced, isFalse);
  });

  test("grandparents' siblings", () {
    final dad = f.addFather(me, 'dad');
    final mom = f.addMother(me, 'mom');
    final gf = f.addFather(dad, 'gf', birthYear: 1940);
    final gm = f.addMother(dad, 'gm');
    final mgm = f.addMother(mom, 'mgm');
    final gfEB = f.addSibling(gf, 'gfEB', Gender.male, birthYear: 1930);
    final gfYB = f.addSibling(gf, 'gfYB', Gender.male, birthYear: 1945);
    final gfZ = f.addSibling(gf, 'gfZ', Gender.female);
    final gmB = f.addSibling(gm, 'gmB', Gender.male);
    final mgmZ = f.addSibling(mgm, 'mgmZ', Gender.female);
    expect(key(gfEB), 'F.F.eB');
    expect(key(gfYB), 'F.F.yB');
    expect(key(gfZ), 'F.F.Z');
    expect(key(gmB), 'F.M.B');
    expect(key(mgmZ), 'M.M.Z');
    expect(kinTerms['F.F.eB']!.teochew, 'เหล่าแปะ');
    expect(kinTerms['M.M.Z']!.teochew, 'เหล่าอี๊');
  });

  test("husband's siblings", () {
    final h = f.addSpouse(me, 'h', birthYear: 1990);
    f.addFather(h, 'hf');
    final hb = f.addSibling(h, 'hb', Gender.male, birthYear: 1980);
    final hz = f.addSibling(h, 'hz', Gender.female, birthYear: 2000);
    expect(key(hb), 'H.eB');
    expect(key(hz), 'H.yZ');
    expect(kinTerms['H.yZ']!.hanzi, '小姑');
  });

  test('prefix tables line up', () {
    expect(orderTeochew.length, orderHanzi.length);
    expect(orderHainan.length, orderHanzi.length);
    expect(orderThai.length, orderHanzi.length);
    expect(orderEnglish.length, orderHanzi.length);
  });
}

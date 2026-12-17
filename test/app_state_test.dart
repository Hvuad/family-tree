import 'package:family_tree/i18n.dart';
import 'package:family_tree/models/person.dart';
import 'package:family_tree/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('correct answers give points with a streak bonus', () {
    final s = AppState();
    s.recordAnswer(correct: true, cardKey: 'F', lang: TermLang.thai);
    expect(s.points, 10);
    s.recordAnswer(correct: true, cardKey: 'M', lang: TermLang.thai);
    expect(s.points, 22);
    expect(s.streak, 2);
    s.recordAnswer(correct: false, cardKey: 'M', lang: TermLang.thai);
    expect(s.streak, 0);
    expect(s.bestStreak, 2);
    expect(s.points, 22);
    expect(s.cards, {'F', 'M'});
  });

  test('badges: first, streak5, streak10, hainan, collector', () {
    final s = AppState();
    final first = s.recordAnswer(correct: true, cardKey: 'F', lang: TermLang.hainan);
    expect(first, ['first']);
    final keys = AppState.collectibleKeys;
    final all = <String>[...first];
    for (var i = 1; i < 20; i++) {
      all.addAll(s.recordAnswer(correct: true, cardKey: keys[i], lang: TermLang.hainan));
    }
    expect(all, containsAll(['first', 'streak5', 'streak10', 'hainan', 'collector']));
    // Each badge only once.
    expect(all.toSet().length, all.length);
  });

  test('wrong answers do not collect cards', () {
    final s = AppState();
    s.recordAnswer(correct: false, cardKey: 'F', lang: TermLang.thai);
    expect(s.cards, isEmpty);
  });

  test('finishLevel: stars, unlocking, best score kept', () {
    final s = AppState();
    expect(s.levelUnlocked(0), isTrue);
    expect(s.levelUnlocked(1), isFalse);
    var (unlocked, _) = s.finishLevel(0, 2);
    expect(s.stars[0] ?? 0, 0);
    expect(unlocked, isFalse);
    (unlocked, _) = s.finishLevel(0, 4);
    expect(s.stars[0], 1);
    expect(unlocked, isTrue);
    expect(s.levelUnlocked(1), isTrue);
    (unlocked, _) = s.finishLevel(0, 6);
    expect(s.stars[0], 2);
    expect(unlocked, isFalse, reason: 'already unlocked');
    s.finishLevel(0, 1);
    expect(s.stars[0], 2, reason: 'keeps the best');
    s.finishLevel(0, 8);
    expect(s.stars[0], 3);
  });

  test('3 stars on paternal/maternal and all levels award badges', () {
    final s = AppState();
    final earned = <String>[];
    for (var i = 0; i < levelCount; i++) {
      earned.addAll(s.finishLevel(i, questionsPerLevel).$2);
    }
    expect(earned, containsAll(['paternal', 'maternal', 'allstars']));
  });

  test('builder badge after 10 people added to my family', () {
    final s = AppState();
    s.editFamily((f) => f.add('me', Gender.male));
    final earned = <String>[];
    for (var i = 0; i < 10; i++) {
      earned.addAll(s.editFamily((f) => f.addChild(f.me!, 'c$i', Gender.male), added: true));
    }
    expect(earned, ['builder']);
  });

  test('editing the sample family does not count or persist', () async {
    final s = AppState();
    s.setShowSample(true);
    final before = s.sample.people.length;
    s.editFamily((f) => f.addChild(f.me!, 'x', Gender.male), added: true);
    expect(s.sample.people.length, before + 1);
    expect(s.addedPeople, 0);
    expect(s.family.isEmpty, isTrue);
  });

  test('everything persists across a reload', () async {
    final s = AppState();
    s.editFamily((f) {
      final me = f.add('ต้น', Gender.male, birthYear: 1995);
      f.addFather(me, 'พ่อ');
    });
    s.setUiLang(UiLang.en);
    s.setTermLang(TermLang.hainan);
    s.setQuizLang(TermLang.thai);
    s.setSound(false);
    s.setReduceMotion(true);
    s.setDark(true);
    s.recordAnswer(correct: true, cardKey: 'F', lang: TermLang.thai);
    s.finishLevel(0, 8);
    await s.flush();

    final t = AppState();
    await t.load();
    expect(t.family.people.length, 2);
    expect(t.family.me!.name, 'ต้น');
    expect(t.uiLang, UiLang.en);
    expect(t.termLang, TermLang.hainan);
    expect(t.quizLang, TermLang.thai);
    expect(t.sound, isFalse);
    expect(t.reduceMotion, isTrue);
    expect(t.dark, isTrue);
    expect(t.points, 10);
    expect(t.stars[0], 3);
    expect(t.cards, {'F'});
    expect(t.badges, contains('first'));
  });

  test('corrupt saved data does not crash loading', () async {
    SharedPreferences.setMockInitialValues({'family': '{not json', 'settings': '[]'});
    final s = AppState();
    await s.load();
    expect(s.family.isEmpty, isTrue);
  });

  test('resets', () {
    final s = AppState();
    s.editFamily((f) => f.add('me', Gender.male));
    s.recordAnswer(correct: true, cardKey: 'F', lang: TermLang.thai);
    s.finishLevel(0, 8);
    s.resetProgress();
    expect(s.points, 0);
    expect(s.stars, isEmpty);
    expect(s.cards, isEmpty);
    expect(s.badges, isEmpty);
    s.resetFamily();
    expect(s.family.isEmpty, isTrue);
  });

  group('i18n', () {
    for (final lang in UiLang.values) {
      test('${lang.name}: every badge and level has text', () {
        final s = S(lang);
        expect(s.levelNames.length, levelCount);
        for (final b in allBadges) {
          expect(s.badgeName(b), isNot(b));
          expect(s.badgeDesc(b), isNotEmpty);
        }
        expect(s.appTitle, isNotEmpty);
        expect(s.scoreOf(3, 8), contains('3'));
      });
    }

    test('tree style names in both languages', () {
      for (final t in TreeStyle.values) {
        expect(const S(UiLang.th).treeStyleName(t), isNot(const S(UiLang.en).treeStyleName(t)));
      }
    });

    test('age line', () {
      const th = S(UiLang.th), en = S(UiLang.en);
      expect(th.ageLine(birthYear: 1995, age: 31, alive: true), 'อายุ 31 ปี · เกิด 1995');
      expect(en.ageLine(birthYear: 1995, age: 31, alive: true), '31 years old · born 1995');
      expect(en.ageLine(birthYear: 2025, age: 1, alive: true), '1 year old · born 2025');
      expect(th.ageLine(birthYear: 1910, age: 116, alive: false), 'เกิด 1910');
      expect(th.ageLine(birthYear: null, age: null, alive: true), isNull);
    });

    test('Thai and English differ', () {
      expect(const S(UiLang.th).appTitle, 'ตระกูลของฉัน');
      expect(const S(UiLang.en).appTitle, 'My Family Clan');
    });
  });
}

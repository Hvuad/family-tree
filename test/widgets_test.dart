import 'package:family_tree/audio/sfx.dart';
import 'package:family_tree/i18n.dart';
import 'package:family_tree/models/person.dart';
import 'package:family_tree/state/app_state.dart';
import 'package:family_tree/ui/screens/quiz_screen.dart';
import 'package:family_tree/ui/screens/tree_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'sample_family.dart';

/// Answers every question of the open quiz; [right] decides correctness.
Future<void> playQuiz(WidgetTester tester, {bool Function(int i)? right}) async {
  for (var i = 0; i < questionsPerLevel; i++) {
    final quiz = tester.widget<QuizScreen>(find.byType(QuizScreen));
    final q = quiz.questions[i];
    final ok = right?.call(i) ?? true;
    final idx = ok ? q.options.indexOf(q.answer) : q.options.indexWhere((o) => o != q.answer);
    await tapKey(tester, 'option-$idx', wait: const Duration(milliseconds: 1500));
    expect(find.byKey(const Key('quizFeedback')), findsOneWidget);
    await tapKey(tester, 'quizNext', wait: const Duration(milliseconds: 900));
  }
}

void main() {
  testWidgets('home screen shows the title and menu in Thai', (tester) async {
    await pumpApp(tester);
    expect(find.text('ตระกูลของฉัน'), findsWidgets);
    expect(find.byKey(const Key('menuTree')), findsOneWidget);
    expect(find.byKey(const Key('menuPlay')), findsOneWidget);
    expect(find.byKey(const Key('menuCards')), findsOneWidget);
    expect(find.byKey(const Key('menuGlossary')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('home screen in English on a phone-sized screen', (tester) async {
    await pumpApp(tester, lang: UiLang.en, size: const Size(390, 844));
    expect(find.text('My Family Clan'), findsWidgets);
    expect(find.text('Family Tree'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await drain(tester);
  });

  testWidgets('onboarding creates me, then relatives can be added', (tester) async {
    final app = await pumpApp(tester);
    await tapKey(tester, 'menuTree');
    expect(find.byKey(const Key('onboardName')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('onboardName')), 'ต้น');
    await tapKey(tester, 'onboardStart', wait: const Duration(seconds: 2));
    expect(app.family.people.length, 1);
    expect(find.text('ต้น'), findsOneWidget);

    // Open my card and add a father.
    await tester.tap(find.text('ต้น'));
    await settle(tester);
    await tapKey(tester, 'add-father');
    await tester.enterText(find.byKey(const Key('newName')), 'สมชาย');
    await typeOnNumpad(tester, 'newYear', '1965');
    await tapKey(tester, 'newSave', wait: const Duration(seconds: 2));
    expect(app.family.people.length, 2);
    expect(find.text('สมชาย'), findsOneWidget);
    expect(find.text('ป๊า / เตี่ย'), findsOneWidget, reason: 'Teochew term on the card');

    // Add an elder brother to the father → อาแปะ.
    await tester.tap(find.text('สมชาย'));
    await settle(tester);
    await tapKey(tester, 'add-brother');
    await tester.enterText(find.byKey(const Key('newName')), 'สมศักดิ์');
    await typeOnNumpad(tester, 'newYear', '1960');
    await tapKey(tester, 'newSave', wait: const Duration(seconds: 2));
    expect(find.text('สมศักดิ์'), findsOneWidget);
    // Father + his elder brother = two brothers, so the eldest is 大伯.
    expect(find.text('ตั่วแปะ'), findsOneWidget);
    expect(app.addedPeople, 2);
    await drain(tester);
  });

  testWidgets('nickname and full name: onboarding, add relative, edit', (tester) async {
    final app = await pumpApp(tester);
    await tapKey(tester, 'menuTree');
    await tester.enterText(find.byKey(const Key('onboardName')), 'ต้น');
    await tester.enterText(find.byKey(const Key('onboardFullName')), 'ธนากร ตั้งสกุล');
    await tapKey(tester, 'onboardStart', wait: const Duration(seconds: 2));
    expect(app.family.me!.fullName, 'ธนากร ตั้งสกุล');
    expect(find.text('ธนากร ตั้งสกุล'), findsOneWidget, reason: 'full name under the nickname');

    // A relative with only a full name shows it as the main name.
    await tester.tap(find.text('ต้น'));
    await settle(tester);
    await tapKey(tester, 'add-mother');
    await tester.enterText(find.byKey(const Key('newFullName')), 'มาลี ตั้งสกุล');
    await tapKey(tester, 'newSave', wait: const Duration(seconds: 2));
    final mom = app.family.father(app.family.me!) ?? app.family.mother(app.family.me!)!;
    expect(mom.name, '');
    expect(mom.fullName, 'มาลี ตั้งสกุล');
    expect(find.text('มาลี ตั้งสกุล'), findsOneWidget);

    // Give her a nickname from the person card.
    await tester.tap(find.text('มาลี ตั้งสกุล'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('personName')), 'แม่ลี');
    await tester.enterText(find.byKey(const Key('personFullName')), 'มาลี ใจดี');
    await tester.pump();
    expect(mom.name, 'แม่ลี');
    expect(mom.fullName, 'มาลี ใจดี');
    await tapKey(tester, 'closeSheet');
    expect(find.text('แม่ลี'), findsOneWidget);
    expect(find.text('มาลี ใจดี'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('two spouses, and a child with the second one', (tester) async {
    final app = await pumpApp(tester, setup: (s) => s.editFamily((f) => f.add('ต้น', Gender.male)));
    await tapKey(tester, 'menuTree');

    Future<void> add(String on, String rel, String name, {String? otherParent}) async {
      await tester.tap(find.text(on).first);
      await settle(tester);
      await tapKey(tester, 'add-$rel');
      await tester.enterText(find.byKey(const Key('newName')), name);
      if (otherParent != null) {
        final id = app.family.people.values.firstWhere((p) => p.name == otherParent).id;
        await tapKey(tester, 'otherParent-$id', wait: const Duration(milliseconds: 300));
      }
      await tapKey(tester, 'newSave', wait: const Duration(seconds: 2));
    }

    await add('ต้น', 'spouse', 'ฝน');
    await add('ต้น', 'spouse', 'ดาว');
    final me = app.family.me!;
    expect(app.family.spouses(me).map((p) => p.name), ['ฝน', 'ดาว']);
    expect(find.text('ฝน'), findsOneWidget);
    expect(find.text('ดาว'), findsOneWidget);

    // With two wives the dialog asks who the mother is.
    await add('ต้น', 'son', 'ภูมิ', otherParent: 'ดาว');
    final son = app.family.people.values.firstWhere((p) => p.name == 'ภูมิ');
    expect(app.family.mother(son)!.name, 'ดาว');
    expect(find.text('ภูมิ'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('tree style picker switches and saves the style', (tester) async {
    final app = await pumpApp(tester, setup: (s) => s.family = buildSampleFamily());
    await tapKey(tester, 'menuTree');
    expect(app.treeStyle, TreeStyle.storybook);
    for (final t in TreeStyle.values.reversed) {
      await tapKey(tester, 'treeStyleButton');
      expect(find.text('สไตล์ต้นไม้'), findsOneWidget);
      await tapKey(tester, 'treeStyle-${t.name}');
      expect(app.treeStyle, t);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      // Close the sheet and let the tree paint in this style for a while.
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: t.name);
    }
    // Saved and restored.
    await app.flush();
    final again = AppState();
    await again.load();
    expect(again.treeStyle, TreeStyle.storybook);
    await drain(tester);
  });

  testWidgets('compact style fits everyone on screen; fit-all works in any style', (tester) async {
    final app = await pumpApp(tester, setup: (s) {
      s.family = buildSampleFamily();
      s.setTreeStyle(TreeStyle.compact);
    });
    await tapKey(tester, 'menuTree');
    await tester.pump(const Duration(seconds: 2));
    final view = tester.getRect(find.byType(InteractiveViewer));
    for (final id in app.family.people.keys) {
      final r = tester.getRect(find.byKey(ValueKey('pos-$id')));
      expect(view.inflate(1).contains(r.center), isTrue, reason: '$id at $r is off screen');
    }
    expect(tester.takeException(), isNull);

    // Storybook: centred on me, so some people are off screen; fit-all brings them in.
    await tapKey(tester, 'treeStyleButton');
    await tapKey(tester, 'treeStyle-storybook');
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(seconds: 2));
    await tapKey(tester, 'fitAll');
    await tester.pump(const Duration(seconds: 2));
    for (final id in app.family.people.keys) {
      final r = tester.getRect(find.byKey(ValueKey('pos-$id')));
      expect(view.inflate(1).contains(r.center), isTrue, reason: id);
    }
    await drain(tester);
  });

  testWidgets('ages show on avatars and in the person card', (tester) async {
    final app = await pumpApp(tester, setup: (s) => s.editFamily((f) {
          final me = f.add('me', Gender.male, birthYear: 1995);
          f.addFather(me, 'dad', birthYear: 1965).alive = false;
          f.addMother(me, 'mom');
        }));
    final age = DateTime.now().year - 1995;
    await tapKey(tester, 'menuTree');
    final me = app.family.me!;
    expect(find.descendant(of: find.byKey(Key('age-${me.id}')), matching: find.text('$age')), findsOneWidget);
    // No badge for someone who has passed away or has no birth year.
    final dad = app.family.father(me)!, mom = app.family.mother(me)!;
    expect(find.byKey(Key('age-${dad.id}')), findsNothing);
    expect(find.byKey(Key('age-${mom.id}')), findsNothing);

    await tester.tap(find.text('me'));
    await settle(tester);
    expect(find.text('🎂 อายุ $age ปี · เกิด 1995'), findsOneWidget);

    // Typing a new birth year updates the age live.
    await typeOnNumpad(tester, 'personYear', '', done: false);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('numpad-back')));
    }
    for (final d in '2000'.split('')) {
      await tester.tap(find.byKey(Key('numpad-$d')));
    }
    await tester.tap(find.byKey(const Key('numpad-done')));
    await settle(tester);
    expect(me.birthYear, 2000);
    expect(find.text('🎂 อายุ ${DateTime.now().year - 2000} ปี · เกิด 2000'), findsOneWidget);

    // Or type the age instead: the field switches, keeping the value.
    await tester.tap(find.descendant(of: find.byKey(const Key('personYearMode')), matching: find.text('อายุ')));
    await settle(tester, const Duration(milliseconds: 600));
    final now = DateTime.now().year;
    expect(find.descendant(of: find.byKey(const Key('personYear')), matching: find.text('${now - 2000}')), findsOneWidget);
    await typeOnNumpad(tester, 'personYear', '', done: false);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('numpad-back')));
    }
    for (final d in '40'.split('')) {
      await tester.tap(find.byKey(Key('numpad-$d')));
    }
    await tester.tap(find.byKey(const Key('numpad-done')));
    await settle(tester);
    expect(me.birthYear, now - 40);
    expect(find.text('เกิดปี ค.ศ. ${now - 40} (พ.ศ. ${now - 40 + 543})'), findsOneWidget);
    expect(find.text('🎂 อายุ 40 ปี · เกิด ${now - 40}'), findsOneWidget);
    await tapKey(tester, 'closeSheet');

    await tester.tap(find.text('dad'));
    await settle(tester);
    expect(find.text('🎂 เกิด 1965'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('person sheet: rename, set as me, delete', (tester) async {
    final app = await pumpApp(tester, setup: (s) => s.editFamily((f) {
          final me = f.add('me', Gender.male);
          f.addFather(me, 'dad');
        }));
    await tapKey(tester, 'menuTree');
    await tester.tap(find.text('dad'));
    await settle(tester);
    expect(find.text('ฉันเรียกว่า · พ่อ'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('personName')), 'papa');
    await tester.pump();
    expect(app.family.people.values.any((p) => p.name == 'papa'), isTrue);

    await tapKey(tester, 'setAsMe');
    expect(app.family.me!.name, 'papa');

    await tester.tap(find.text('me'));
    await settle(tester);
    await tapKey(tester, 'deletePerson');
    await tapKey(tester, 'confirmYes');
    expect(app.family.people.length, 1);
    await drain(tester);
  });

  testWidgets('sample family tree shows birth-order terms', (tester) async {
    await pumpApp(tester, setup: (s) => s.family = buildSampleFamily());
    await tapKey(tester, 'menuTree', wait: const Duration(seconds: 3));
    expect(find.text('ตั่วแปะ'), findsOneWidget);
    expect(find.text('สมศักดิ์'), findsOneWidget);
    await tapKey(tester, 'centerOnMe');
    expect(tester.takeException(), isNull);
    await drain(tester);
  });

  testWidgets('with too few relatives, a level says so and offers the tree (no sample family)', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'menuPlay');
    expect(find.text('ครอบครัวตัวอย่าง'), findsNothing);
    await tapKey(tester, 'level-0');
    expect(find.byType(QuizScreen), findsNothing);
    expect(find.byKey(const Key('notEnough')), findsOneWidget);
    await tester.tap(find.byType(SnackBarAction));
    await settle(tester);
    expect(find.byType(TreeScreen), findsOneWidget);
    await drain(tester);
  });

  testWidgets('a perfect quiz gives 3 stars, unlocks level 2, collects cards', (tester) async {
    final app = await pumpApp(tester, setup: (s) => s.family = buildSampleFamily());
    await tapKey(tester, 'menuPlay');
    await tapKey(tester, 'level-0');
    expect(find.byType(QuizScreen), findsOneWidget);
    await playQuiz(tester);
    expect(find.byKey(const Key('resultTitle')), findsOneWidget);
    expect(find.text('ตอบถูก 8 จาก 8 ข้อ'), findsOneWidget);
    expect(app.stars[0], 3);
    expect(app.levelUnlocked(1), isTrue);
    expect(app.points, greaterThan(80));
    expect(app.cards, isNotEmpty);
    expect(app.badges, containsAll(['first', 'streak5']));
    expect(SfxPlayer.instance.history, contains(Sfx.correct));
    await tapKey(tester, 'backToMap');
    expect(find.byKey(const Key('level-1')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('wrong answers show the right one and lower the stars', (tester) async {
    final app = await pumpApp(tester, setup: (s) => s.family = buildSampleFamily());
    await tapKey(tester, 'menuPlay');
    await tapKey(tester, 'level-0');
    await playQuiz(tester, right: (i) => i.isEven);
    expect(find.text('ตอบถูก 4 จาก 8 ข้อ'), findsOneWidget);
    expect(app.stars[0], 1);
    expect(app.streak, 0);
    await tapKey(tester, 'playAgain');
    expect(find.byType(QuizScreen), findsOneWidget);
    await drain(tester);
  });

  testWidgets('locked levels cannot be played', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'menuPlay');
    await tapKey(tester, 'level-3');
    expect(find.byType(QuizScreen), findsNothing);
    expect(find.text('ล็อกอยู่ ผ่านด่านก่อนหน้าก่อน'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('settings switch the UI to English and night mode', (tester) async {
    final app = await pumpApp(tester);
    await tapKey(tester, 'menuSettings');
    await tester.tap(find.text('English'));
    await settle(tester);
    expect(app.uiLang, UiLang.en);
    expect(find.text('Settings'), findsOneWidget);
    await tapKey(tester, 'darkSwitch');
    expect(app.dark, isTrue);
    await tapKey(tester, 'soundSwitch');
    expect(app.sound, isFalse);
    await tapKey(tester, 'motionSwitch');
    expect(app.reduceMotion, isTrue);
    await goBack(tester);
    await settle(tester);
    expect(find.text('My Family Clan'), findsWidgets);
    await drain(tester);
  });

  testWidgets('reset progress asks first', (tester) async {
    final app = await pumpApp(tester, setup: (s) => s.recordAnswer(correct: true, cardKey: 'F', lang: TermLang.thai));
    await tapKey(tester, 'menuSettings');
    await tester.scrollUntilVisible(find.byKey(const Key('resetProgress')), 200);
    await settle(tester);
    await tapKey(tester, 'resetProgress');
    await tapKey(tester, 'confirmNo');
    expect(app.points, 10);
    await tapKey(tester, 'resetProgress');
    await tapKey(tester, 'confirmYes');
    expect(app.points, 0);
    await drain(tester);
  });

  testWidgets('settings opens the account screen with the sign-in form', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'menuSettings');
    await tapKey(tester, 'openAccount');
    expect(find.byKey(const Key('acctEmail')), findsOneWidget);
    expect(find.byKey(const Key('acctName')), findsNothing);
    await tapKey(tester, 'acctToggle');
    expect(find.byKey(const Key('acctName')), findsOneWidget, reason: 'sign-up asks for a name');
    await drain(tester);
  });

  testWidgets('the app opens on sign in (or register) until someone signs in', (tester) async {
    await pumpApp(tester, requireSignIn: true);
    expect(find.byKey(const Key('welcomeScreen')), findsOneWidget);
    expect(find.byKey(const Key('homeScreen')), findsNothing);
    expect(find.byKey(const Key('menuTree')), findsNothing, reason: 'the game is behind sign-in');
    // Starts on sign in: email and password; no server to pick.
    expect(find.byKey(const Key('acctName')), findsNothing);
    expect(find.byKey(const Key('acctEmail')), findsOneWidget);
    expect(find.byKey(const Key('acctPassword2')), findsNothing);
    expect(find.byKey(const Key('acctServer')), findsNothing);
    expect(find.byKey(const Key('acctShowServer')), findsNothing);
    // "Create account" adds a name and a second password box.
    await tapKey(tester, 'acctToggle');
    expect(find.byKey(const Key('acctName')), findsOneWidget);
    expect(find.byKey(const Key('acctPassword2')), findsOneWidget);
    await tapKey(tester, 'acctToggle'); // back to sign in
    // Language toggle works before signing in.
    expect(find.text('สมัครสมาชิก'), findsNothing);
    await tester.tap(find.text('English'));
    await settle(tester);
    expect(find.text('My Family Clan'), findsWidgets);
    await drain(tester);
  });

  testWidgets('a signed-in device opens straight on the home screen', (tester) async {
    await pumpApp(tester, requireSignIn: true, setup: (s) {
      s.sync.account = (token: 't', id: 'u1', name: 'Test', email: 't@example.com');
    });
    expect(find.byKey(const Key('homeScreen')), findsOneWidget);
    expect(find.byKey(const Key('welcomeScreen')), findsNothing);
    // Signing out from the account screen goes back to the sign-in screen.
    await tapKey(tester, 'menuSettings');
    await tapKey(tester, 'openAccount');
    await tapKey(tester, 'signOut', wait: const Duration(seconds: 2));
    expect(find.byKey(const Key('welcomeScreen')), findsOneWidget);
    expect(find.byKey(const Key('homeScreen')), findsNothing);
    expect(find.byKey(const Key('signOut')), findsNothing, reason: 'the account screen was closed');
    await drain(tester);
  });

  testWidgets('system / swipe back does not close a screen; the back button does', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'menuGlossary');
    expect(find.byKey(const Key('glossarySearch')), findsOneWidget);
    // What Android's back gesture (and back key) sends.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byKey(const Key('glossarySearch')), findsOneWidget, reason: 'swipe back is off');
    await tapKey(tester, 'backButton');
    expect(find.byKey(const Key('glossarySearch')), findsNothing);
    expect(find.byKey(const Key('menuTree')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('glossary search', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'menuGlossary');
    expect(find.byKey(const Key('term-F')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('glossarySearch')), 'อากู๋');
    await settle(tester);
    expect(find.byKey(const Key('term-M.eB')), findsOneWidget);
    expect(find.byKey(const Key('term-M.yB')), findsOneWidget);
    expect(find.byKey(const Key('term-F')), findsNothing);
    await drain(tester);
  });

  testWidgets('collection shows owned cards and flips them', (tester) async {
    await pumpApp(tester, setup: (s) {
      s.recordAnswer(correct: true, cardKey: 'F.eB', lang: TermLang.teochew);
    });
    await tapKey(tester, 'menuCards');
    expect(find.text('สะสมแล้ว 1 / ${AppState.collectibleKeys.length} ใบ'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('card-F.eB')), 300);
    await settle(tester);
    expect(find.text('阿伯'), findsOneWidget);
    await tapKey(tester, 'card-F.eB');
    expect(find.text('อาแปะ'), findsOneWidget, reason: 'back of the card');
    await drain(tester);
  });

  testWidgets('badges dialog lists every badge', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'badgesChip');
    expect(find.text('ก้าวแรก'), findsOneWidget);
    expect(find.text('ดาวครบทุกด่าน'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('reduced motion still renders every screen', (tester) async {
    await pumpApp(tester, setup: (s) {
      s.setReduceMotion(true);
      s.setDark(true);
      s.family = buildSampleFamily();
    });
    for (final k in ['menuTree', 'menuPlay', 'menuCards', 'menuGlossary', 'menuSettings']) {
      await tapKey(tester, k);
      expect(tester.takeException(), isNull, reason: k);
      await goBack(tester);
      await settle(tester);
    }
    await drain(tester);
  });
}

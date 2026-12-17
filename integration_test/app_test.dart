import 'package:family_tree/i18n.dart';
import 'package:family_tree/state/app_state.dart';
import 'package:family_tree/ui/screens/quiz_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers.dart';

/// End-to-end: drives the real app on a device (macOS, iOS, Android…)
///   flutter test integration_test -d macos
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> addRelative(WidgetTester tester, String onName, String rel, String name, String year) async {
    await tester.tap(find.text(onName).first);
    await settle(tester, const Duration(milliseconds: 1500));
    await tapKey(tester, 'add-$rel');
    await tester.enterText(find.byKey(const Key('newName')), name);
    await typeOnNumpad(tester, 'newYear', year);
    await tapKey(tester, 'newSave', wait: const Duration(seconds: 2));
  }

  testWidgets('full journey: build a tree, play a level, switch language', (tester) async {
    final app = await pumpApp(tester, lang: UiLang.th, size: const Size(1280, 900));

    // 1. Plant the tree.
    await tapKey(tester, 'menuTree');
    await tester.enterText(find.byKey(const Key('onboardName')), 'ต้น');
    await tapKey(tester, 'onboardStart', wait: const Duration(seconds: 2));
    expect(find.text('ต้น'), findsOneWidget);

    // 2. Parents and a paternal uncle.
    await addRelative(tester, 'ต้น', 'father', 'สมชาย', '1965');
    await addRelative(tester, 'ต้น', 'mother', 'มาลี', '1968');
    await addRelative(tester, 'สมชาย', 'brother', 'สมศักดิ์', '1960');
    await addRelative(tester, 'มาลี', 'sister', 'มาลัย', '1970');
    expect(app.family.people.length, 9, reason: 'me, 2 parents, uncle, aunt + 4 placeholder grandparents');
    expect(find.text('ป๊า / เตี่ย'), findsOneWidget);
    expect(find.text('ม๊า / อาบ๊อ'), findsOneWidget);
    expect(find.text('ตั่วแปะ'), findsOneWidget);
    expect(find.text('หยี่อี๊'), findsOneWidget, reason: "mother's 2nd sister = 二姨");

    // 3. Switch the cards to Thai terms.
    await tester.tap(find.text('ไทย').first);
    await settle(tester);
    expect(find.text('ลุง คนโต'), findsOneWidget);
    expect(find.text('น้า คนที่ 2'), findsOneWidget);
    await goBack(tester);

    // 4. Play level 1 with the sample family and get every answer right.
    await tapKey(tester, 'menuPlay');
    await tapKey(tester, 'level-0');
    for (var i = 0; i < questionsPerLevel; i++) {
      final q = tester.widget<QuizScreen>(find.byType(QuizScreen)).questions[i];
      await tapKey(tester, 'option-${q.options.indexOf(q.answer)}', wait: const Duration(milliseconds: 1500));
      expect(find.text('🎉 ถูกต้อง!'), findsOneWidget);
      await tapKey(tester, 'quizNext', wait: const Duration(milliseconds: 900));
    }
    expect(find.text('ตอบถูก 8 จาก 8 ข้อ'), findsOneWidget);
    expect(app.stars[0], 3);
    await settle(tester, const Duration(seconds: 4));
    await tapKey(tester, 'backToMap');
    await goBack(tester);

    // 5. Cards were collected.
    await tapKey(tester, 'menuCards');
    expect(app.cards, isNotEmpty);
    expect(find.textContaining('สะสมแล้ว ${app.cards.length} /'), findsOneWidget);
    await goBack(tester);

    // 6. English UI.
    await tapKey(tester, 'menuSettings');
    await tester.tap(find.text('English'));
    await settle(tester);
    await goBack(tester);
    expect(find.text('My Family Clan'), findsWidgets);
    expect(find.text('Play the Quiz'), findsOneWidget);

    // 7. Everything was saved.
    await app.flush();
    final reloaded = AppState();
    await reloaded.load();
    expect(reloaded.family.people.length, 9);
    expect(reloaded.uiLang, UiLang.en);
    expect(reloaded.stars[0], 3);

    await drain(tester);
  });
}

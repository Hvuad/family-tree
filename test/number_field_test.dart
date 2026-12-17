import 'package:family_tree/audio/sfx.dart';
import 'package:family_tree/state/app_state.dart';
import 'package:family_tree/ui/theme.dart';
import 'package:family_tree/ui/widgets/number_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'helpers.dart';

void main() {
  late TextEditingController c;
  late List<String> changes;
  String? submitted;

  Future<void> pumpField(WidgetTester tester) async {
    Fonts.useGoogleFonts = false;
    SfxPlayer.available = false;
    c = TextEditingController();
    changes = [];
    submitted = null;
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => AppState(),
      child: MaterialApp(
        home: Scaffold(
          body: Column(children: [
            NumberField(
              key: const Key('year'),
              controller: c,
              label: 'Year',
              onChanged: changes.add,
              onSubmitted: (v) => submitted = v,
            ),
            const TextField(key: Key('other')),
          ]),
        ),
      ),
    ));
  }

  testWidgets('numpad is hidden until the field is focused', (tester) async {
    await pumpField(tester);
    expect(find.byKey(const Key('numpad')), findsNothing);
    await tester.tap(find.byType(TextField).first);
    await settle(tester, const Duration(milliseconds: 500));
    expect(find.byKey(const Key('numpad')), findsOneWidget);
    for (final k in ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'back', 'done']) {
      expect(find.byKey(Key('numpad-$k')), findsOneWidget, reason: k);
    }
  });

  testWidgets('typing, backspace, max length and done', (tester) async {
    await pumpField(tester);
    await typeOnNumpad(tester, 'year', '19655', done: false);
    expect(c.text, '1965', reason: 'capped at 4 digits');
    await tester.tap(find.byKey(const Key('numpad-back')));
    await tester.pump();
    expect(c.text, '196');
    await tester.tap(find.byKey(const Key('numpad-8')));
    await tester.pump();
    expect(c.text, '1968');
    expect(changes.last, '1968');
    await tester.tap(find.byKey(const Key('numpad-done')));
    await settle(tester, const Duration(milliseconds: 500));
    expect(submitted, '1968');
    expect(find.byKey(const Key('numpad')), findsNothing);
  });

  testWidgets('tapping numpad keys keeps the field focused', (tester) async {
    await pumpField(tester);
    await typeOnNumpad(tester, 'year', '12', done: false);
    expect(find.byKey(const Key('numpad')), findsOneWidget);
    // Focusing another field closes the numpad.
    await tester.tap(find.byKey(const Key('other')));
    await settle(tester, const Duration(milliseconds: 500));
    expect(find.byKey(const Key('numpad')), findsNothing);
    expect(c.text, '12');
  });

  testWidgets('a physical keyboard still works', (tester) async {
    await pumpField(tester);
    await tester.tap(find.byType(TextField).first);
    await settle(tester, const Duration(milliseconds: 500));
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
    expect(c.text, '205');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    expect(c.text, '20');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester, const Duration(milliseconds: 500));
    expect(submitted, '20');
    expect(find.byKey(const Key('numpad')), findsNothing);
  });
}

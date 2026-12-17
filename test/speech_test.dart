import 'package:family_tree/audio/speech.dart';
import 'package:family_tree/state/app_state.dart';
import 'package:family_tree/kinship/terms.dart';
import 'package:family_tree/ui/widgets/speak_button.dart';
import 'package:family_tree/ui/widgets/term_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'helpers.dart';

void main() {
  setUp(() {
    Speaker.available = false;
    Speaker.instance.history.clear();
    Speaker.instance.speaking.value = null;
  });

  test('clean turns readings into speakable text', () {
    expect(Speaker.clean('ม๊า / อาบ๊อ'), 'ม๊า, อาบ๊อ');
    expect(Speaker.clean('เบ๊ะเด ~'), 'เบ๊ะเด');
    expect(Speaker.clean('อาโก๊ ?'), 'อาโก๊');
    expect(Speaker.clean(noTerm), '');
    expect(Speaker.clean('อากง (ไหล่กง)'), 'อากง (ไหล่กง)');
  });

  test('speak records, and a second tap on the same text stops it', () async {
    await Speaker.instance.speak('ม๊า / อาบ๊อ');
    expect(Speaker.instance.history, ['ม๊า, อาบ๊อ']);
    expect(Speaker.instance.speaking.value, 'ม๊า, อาบ๊อ');
    await Speaker.instance.speak('ม๊า / อาบ๊อ');
    expect(Speaker.instance.speaking.value, isNull);
    await Speaker.instance.speak(noTerm);
    expect(Speaker.instance.history, hasLength(1), reason: 'nothing to say for —');
  });

  testWidgets('term table has a speaker button per language', (tester) async {
    final t = kinTerms['F.eB']!;
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => AppState(),
      child: MaterialApp(home: Scaffold(body: TermTable(term: t))),
    ));
    expect(find.byType(SpeakButton), findsNWidgets(3));
    await tester.tap(find.byKey(Key('speak-${Speaker.clean(t.teochew)}')));
    await tester.pump();
    expect(Speaker.instance.history.last, Speaker.clean(t.teochew));
    expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget, reason: 'playing state');
    await tester.pump(const Duration(seconds: 10)); // fallback stop
    expect(Speaker.instance.speaking.value, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('glossary rows read the term aloud', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'menuGlossary');
    final thai = kinTerms['F']!.thai;
    await tester.tap(find.byKey(Key('speak-$thai')).first);
    await tester.pump();
    expect(Speaker.instance.history.last, thai);
    await drain(tester);
  });
}

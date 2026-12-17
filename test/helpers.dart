import 'package:family_tree/audio/sfx.dart';
import 'package:family_tree/audio/speech.dart';
import 'package:family_tree/i18n.dart';
import 'package:family_tree/main.dart';
import 'package:family_tree/state/app_state.dart';
import 'package:family_tree/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Starts the app with a fresh state, no network fonts and no audio.
Future<AppState> pumpApp(
  WidgetTester tester, {
  UiLang lang = UiLang.th,
  // Most tests check Teochew terms; the app itself starts in Thai.
  TermLang terms = TermLang.teochew,
  Size size = const Size(1280, 900),
  void Function(AppState s)? setup,
  bool requireSignIn = false,
  http.Client? client,
  Uri? link,
}) async {
  Fonts.useGoogleFonts = false;
  SfxPlayer.available = false;
  Speaker.available = false;
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = AppState(syncClient: client, syncPoll: null);
  await state.load();
  state.setUiLang(lang);
  state.setTermLang(terms);
  state.setQuizLang(terms);
  setup?.call(state);
  await tester.pumpWidget(FamilyTreeApp(state: state, requireSignIn: requireSignIn, link: link));
  await settle(tester);
  return state;
}

/// The app always has gentle background motion, so pumpAndSettle never
/// finishes: pump a fixed time instead.
Future<void> settle(WidgetTester tester, [Duration d = const Duration(seconds: 2)]) async {
  for (var t = Duration.zero; t < d; t += const Duration(milliseconds: 100)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapKey(WidgetTester tester, String key, {Duration wait = const Duration(seconds: 1)}) async {
  final f = find.byKey(Key(key));
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await settle(tester, wait);
}

/// Lets pending animations and delayed sounds finish before the test ends.
Future<void> drain(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await settle(tester, const Duration(seconds: 6));
}

/// Taps the game top bar's back button.
Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back_rounded).last);
  await settle(tester, const Duration(seconds: 1));
}

/// Focuses a [NumberField] and types [digits] on its on-screen numpad.
Future<void> typeOnNumpad(WidgetTester tester, String fieldKey, String digits, {bool done = true}) async {
  await tester.tap(find.descendant(of: find.byKey(Key(fieldKey)), matching: find.byType(TextField)));
  await settle(tester, const Duration(milliseconds: 600));
  expect(find.byKey(const Key('numpad')), findsOneWidget);
  for (final d in digits.split('')) {
    await tester.tap(find.byKey(Key('numpad-$d')));
    await tester.pump(const Duration(milliseconds: 50));
  }
  if (done) {
    await tester.tap(find.byKey(const Key('numpad-done')));
    await settle(tester, const Duration(milliseconds: 600));
  }
}

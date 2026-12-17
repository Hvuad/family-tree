import 'package:family_tree/ui/widgets/thai_delete.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue v(String text, [int? at]) =>
    TextEditingValue(text: text, selection: TextSelection.collapsed(offset: at ?? text.length));

void main() {
  group('deleteThaiChar', () {
    test('backspace removes only the tone mark', () {
      final r = deleteThaiChar(v('ก้'), forward: false)!;
      expect(r.text, 'ก');
      expect(r.selection.baseOffset, 1);
    });

    test('backspace removes an upper vowel, then the consonant', () {
      var r = deleteThaiChar(v('กิ'), forward: false)!;
      expect(r.text, 'ก');
      r = deleteThaiChar(r, forward: false)!;
      expect(r.text, '');
    });

    test('stacked vowel + tone mark come off one at a time', () {
      var r = deleteThaiChar(v('กี้'), forward: false)!;
      expect(r.text, 'กี');
      r = deleteThaiChar(r, forward: false)!;
      expect(r.text, 'ก');
    });

    test('works in the middle of text', () {
      final r = deleteThaiChar(v('ป้าน้า', 2), forward: false)!;
      expect(r.text, 'ปาน้า');
      expect(r.selection.baseOffset, 1);
    });

    test('forward delete removes one character after the caret', () {
      final r = deleteThaiChar(v('ก้า', 1), forward: true)!;
      expect(r.text, 'กา');
      expect(r.selection.baseOffset, 1);
    });

    test('non-Thai text, selections and edges use the normal delete', () {
      expect(deleteThaiChar(v('abc'), forward: false), isNull);
      expect(deleteThaiChar(v('👍🏽'), forward: false), isNull);
      expect(deleteThaiChar(v(''), forward: false), isNull);
      expect(deleteThaiChar(v('ก', 0), forward: false), isNull);
      expect(deleteThaiChar(v('ก', 1), forward: true), isNull);
      expect(
        deleteThaiChar(const TextEditingValue(text: 'กข', selection: TextSelection(baseOffset: 0, extentOffset: 2)), forward: false),
        isNull,
      );
    });
  });

  testWidgets('Backspace in a real text field deletes Thai per character', (tester) async {
    final c = TextEditingController(text: 'ป้า');
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => ThaiDeleteScope(child: child!),
      home: Scaffold(body: TextField(controller: c, autofocus: true)),
    ));
    await tester.pump();
    c.selection = TextSelection.collapsed(offset: c.text.length);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(c.text, 'ป้', reason: 'า removed');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(c.text, 'ป', reason: 'only the tone mark ้ removed');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(c.text, '');
  });

  testWidgets('English text still deletes normally', (tester) async {
    final c = TextEditingController(text: 'ab');
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => ThaiDeleteScope(child: child!),
      home: Scaffold(body: TextField(controller: c, autofocus: true)),
    ));
    await tester.pump();
    c.selection = TextSelection.collapsed(offset: 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(c.text, 'a');
  });

  testWidgets('without the scope Flutter deletes the whole cluster', (tester) async {
    final c = TextEditingController(text: 'ป้');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: TextField(controller: c, autofocus: true))));
    await tester.pump();
    c.selection = TextSelection.collapsed(offset: c.text.length);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(c.text, '', reason: 'this is the behaviour ThaiDeleteScope fixes');
  });
}

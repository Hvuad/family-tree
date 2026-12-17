import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

/// The server's /api/glossary, in memory.
class FakeGlossary {
  final terms = <String, Map<String, dynamic>>{
    'u.other1': {'key': 'u.other1', 'category': 'other', 'relation': 'someone else', 'thai': 'คนอื่น', 'createdBy': 'user-2'},
  };

  late final client = MockClient((req) async {
    http.Response json(int code, Object? body) =>
        http.Response.bytes(utf8.encode(jsonEncode(body)), code, headers: {'content-type': 'application/json'});
    final path = req.url.path;
    if (path == '/api/glossary' && req.method == 'GET') return json(200, terms.values.toList());
    if (path == '/api/glossary' && req.method == 'POST') {
      final b = jsonDecode(req.body) as Map<String, dynamic>;
      terms[b['key'] as String] = {...b, 'createdBy': 'user-1'};
      return json(201, terms[b['key']]);
    }
    final key = Uri.decodeComponent(path.split('/').last);
    if (req.method == 'PATCH') {
      terms[key] = {...terms[key]!, ...jsonDecode(req.body) as Map<String, dynamic>};
      return json(200, terms[key]);
    }
    if (req.method == 'DELETE') {
      terms.remove(key);
      return http.Response('', 204);
    }
    return json(404, {'error': 'not_found'});
  });
}

/// The readings are rich text ("ไทย อาหลาน").
Finder term(String t) => find.descendant(of: find.byType(ListView), matching: find.textContaining(t, findRichText: true));

void main() {
  testWidgets('signed in: add a term, edit it, delete it; others\' terms are not editable', (tester) async {
    final server = FakeGlossary();
    await pumpApp(tester, client: server.client, setup: (s) {
      s.sync.account = (token: 't', id: 'user-1', name: 'Mali', email: 'mali@example.com');
    });
    await tapKey(tester, 'menuGlossary');
    Future<void> search(String q) async {
      await tester.enterText(find.byKey(const Key('glossarySearch')), q);
      await settle(tester);
    }

    await search('คนอื่น');
    expect(term('คนอื่น'), findsOneWidget);
    expect(find.byKey(const Key('editTerm-u.other1')), findsNothing, reason: 'not mine');

    // Add
    await tapKey(tester, 'addTerm');
    await tapKey(tester, 'termCat-paternal');
    await tester.enterText(find.byKey(const Key('termRelation')), 'ลูกพี่ลูกน้องของพ่อ');
    await tester.enterText(find.byKey(const Key('termThai')), 'อาหลาน');
    await tester.enterText(find.byKey(const Key('termTeochew')), 'เปียวแปะ');
    await tapKey(tester, 'termSave');
    final key = server.terms.keys.firstWhere((k) => k != 'u.other1');
    expect(server.terms[key]!['category'], 'paternal');
    await search('อาหลาน');
    expect(term('อาหลาน'), findsOneWidget);
    expect(find.textContaining('เพิ่มโดยผู้ใช้'), findsOneWidget);

    // Edit
    await tapKey(tester, 'editTerm-$key');
    await tester.enterText(find.byKey(const Key('termThai')), 'อาเปียว');
    await tapKey(tester, 'termSave');
    expect(server.terms[key]!['thai'], 'อาเปียว');

    // Search finds it by any reading.
    await search('เปียวแปะ');
    expect(term('อาเปียว'), findsOneWidget);

    // Delete
    await tapKey(tester, 'editTerm-$key');
    await tapKey(tester, 'termDelete');
    await tapKey(tester, 'confirmYes');
    expect(server.terms.containsKey(key), isFalse);
    expect(term('อาเปียว'), findsNothing);
    await drain(tester);
  });

  testWidgets('a term needs a relationship and a Thai term', (tester) async {
    final server = FakeGlossary();
    await pumpApp(tester, client: server.client, setup: (s) {
      s.sync.account = (token: 't', id: 'user-1', name: 'Mali', email: 'mali@example.com');
    });
    await tapKey(tester, 'menuGlossary');
    await tapKey(tester, 'addTerm');
    await tapKey(tester, 'termSave');
    expect(find.byKey(const Key('termError')), findsOneWidget);
    expect(server.terms.length, 1);
    await drain(tester);
  });

  testWidgets('signed out: adding asks to sign in', (tester) async {
    final server = FakeGlossary();
    await pumpApp(tester, client: server.client);
    await tapKey(tester, 'menuGlossary');
    await tapKey(tester, 'addTerm');
    expect(find.text('เข้าสู่ระบบก่อน จึงจะเพิ่มคำเรียกได้'), findsOneWidget);
    expect(find.byKey(const Key('termSave')), findsNothing);
    await drain(tester);
  });
}

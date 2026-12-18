import 'dart:convert';

import 'package:family_tree/models/person.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

/// Ton's family (id 1) with มะลิ in it, invite links, and the invitee's own
/// empty family (id 2).
class FakeFamilyServer {
  FakeFamilyServer({this.used = false, this.role = 'owner', this.reserved = false});
  bool used;

  /// Signed up through the link earlier (the server remembered it).
  bool reserved;

  /// The signed-in user's role in family 1 before joining.
  final String role;
  bool joined = false;
  final calls = <(String, String, Map<String, dynamic>?)>[];

  static const tree = {
    'meId': 'ton',
    'people': [
      {'id': 'ton', 'name': 'ต้น', 'gender': 'male', 'spouseIds': ['mali'], 'seq': 0},
      {'id': 'mali', 'name': 'มะลิ', 'gender': 'female', 'spouseIds': ['ton'], 'seq': 1},
    ],
  };

  late final client = MockClient((req) async {
    final body = req.body.isEmpty ? null : jsonDecode(req.body) as Map<String, dynamic>;
    calls.add((req.method, req.url.path, body));
    http.Response json(int status, Object j, [Map<String, String> h = const {}]) =>
        http.Response.bytes(utf8.encode(jsonEncode(j)), status, headers: {'content-type': 'application/json', ...h});
    final fam1 = {'id': 1, 'name': 'ตั้งสกุล', 'version': 5, 'role': joined ? 'editor' : role};
    switch ((req.method, req.url.path)) {
      case (_, '/api/config'):
        return json(200, {'emailVerification': false, 'passwordReset': false});
      case ('POST', '/api/auth/sign-up/email'):
        reserved = body!['invite'] == 'tok123';
        // Email confirmation on: no session until the link is opened.
        return json(200, {'token': null, 'user': {'id': 'u-mali', 'name': 'Mali', 'email': 'mali@example.com'}});
      case ('POST', '/api/auth/sign-in/email'):
        return json(200, {'token': 't', 'user': {'id': 'u-mali', 'name': 'Mali', 'email': 'mali@example.com'}}, {'set-auth-token': 'tok'});
      case ('GET', '/api/families'):
        return json(200, [if (joined) fam1]);
      case ('POST', '/api/families'):
        return json(201, {'id': 2, 'name': 'Mali', 'version': 0, 'role': 'owner'});
      case ('GET', '/api/families/1'):
        return json(200, {...fam1, ...tree, 'meId': joined ? 'mali' : 'ton'});
      case ('PUT', '/api/families/1' || '/api/families/2'):
        return json(200, {'version': 6});
      case ('GET', '/api/families/2'):
        return json(200, {'id': 2, 'name': 'Mali', 'version': 0, 'role': 'owner', 'meId': null, 'people': []});
      case ('POST', '/api/families/1/invites'):
        return json(201, {'token': 'tok123', 'expiresAt': '2026-12-24T00:00:00.000Z'});
      case ('GET', '/api/invites/tok123'):
        return json(200, {'familyName': 'ตั้งสกุล', 'personName': 'มะลิ', 'invitedBy': 'Ton', 'role': 'editor', 'status': used ? 'used' : 'ok'});
      case ('POST', '/api/invites/tok123/accept'):
        if (used) return json(410, {'error': 'invite_used'});
        joined = true;
        return json(200, {'id': 1, 'name': 'ตั้งสกุล', 'version': 5, 'role': 'editor', 'meId': 'mali'});
      case ('POST', '/api/invites/claim'):
        if (!reserved || joined) return json(200, {'joined': null});
        joined = true;
        return json(200, {'joined': {'id': 1, 'name': 'ตั้งสกุล', 'version': 5, 'role': 'editor', 'meId': 'mali'}});
      case (_, '/api/progress'):
        return json(200, {});
    }
    return json(404, {'error': 'not_found'});
  });

  bool called(String method, String path) => calls.any((c) => c.$1 == method && c.$2 == path);
}

final link = Uri.parse('https://tree.hvd.app/join?invite=tok123');

void main() {
  testWidgets('the owner makes a link for a relative from their card', (tester) async {
    final server = FakeFamilyServer();
    final app = await pumpApp(tester, client: server.client, setup: (s) {
      s.sync.account = (token: 't', id: 'u-ton', name: 'Ton', email: 'ton@example.com');
      s.sync.familyId = 1;
      s.sync.role = 'owner';
      s.editFamily((f) {
        final me = f.add('ต้น', Gender.male, id: 'ton');
        f.addSpouse(me, 'มะลิ');
      });
    });
    final mali = app.family.people.values.firstWhere((p) => p.name == 'มะลิ');
    await tapKey(tester, 'menuTree');

    // Not on my own card.
    await tester.tap(find.text('ต้น'));
    await settle(tester);
    expect(find.byKey(const Key('sharePerson')), findsNothing);
    await tapKey(tester, 'closeSheet');

    await tester.tap(find.text('มะลิ'));
    await settle(tester);
    await tapKey(tester, 'sharePerson');
    expect(find.text('ชวน มะลิ มาร่วมต้นไม้'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const Key('inviteRole')), matching: find.text('ดูได้อย่างเดียว')));
    await settle(tester, const Duration(milliseconds: 500));
    await tapKey(tester, 'inviteMake');

    final made = server.calls.lastWhere((c) => c.$2 == '/api/families/1/invites');
    expect(made.$3, {'personId': mali.id, 'role': 'viewer'});
    expect(find.text('${app.sync.serverUrl}/join?invite=tok123'), findsOneWidget);
    expect(find.byKey(const Key('inviteCopy')), findsOneWidget);
    expect(find.byKey(const Key('inviteSend')), findsOneWidget);
    await tapKey(tester, 'inviteClose');
    await drain(tester);
  });

  testWidgets('only the owner sees the share button', (tester) async {
    final server = FakeFamilyServer(role: 'editor');
    await pumpApp(tester, client: server.client, setup: (s) {
      s.sync.account = (token: 't', id: 'u-b', name: 'B', email: 'b@example.com');
      s.sync.familyId = 1;
      s.sync.role = 'editor';
      s.editFamily((f) => f.addSpouse(f.add('ต้น', Gender.male), 'มะลิ'));
    });
    await tapKey(tester, 'menuTree');
    await tester.tap(find.text('มะลิ'));
    await settle(tester);
    expect(find.byKey(const Key('sharePerson')), findsNothing);
    await drain(tester);
  });

  testWidgets('opening a link signed out: the invite shows, signing in joins as that person', (tester) async {
    final server = FakeFamilyServer();
    final app = await pumpApp(tester, requireSignIn: true, client: server.client, link: link);
    expect(find.byKey(const Key('inviteCard')), findsOneWidget);
    expect(find.text('Ton ชวนคุณเข้าร่วมต้นไม้ครอบครัว "ตั้งสกุล" โดยคุณคือ "มะลิ"'), findsOneWidget);

    await tapKey(tester, 'acctToggle'); // I have an account
    await tester.enterText(find.byKey(const Key('acctEmail')), 'mali@example.com');
    await tester.enterText(find.byKey(const Key('acctPassword')), 'password123');
    await tapKey(tester, 'acctSubmit', wait: const Duration(seconds: 2));

    expect(find.byKey(const Key('homeScreen')), findsOneWidget);
    expect(server.called('POST', '/api/invites/tok123/accept'), isTrue);
    expect(server.called('POST', '/api/families'), isFalse, reason: 'no empty family of my own');
    expect(app.sync.familyId, 1);
    expect(app.sync.role, 'editor');
    expect(app.family.me?.name, 'มะลิ', reason: 'I am มะลิ in this tree');
    expect(app.sync.pendingInvite, isNull);
    await drain(tester);
  });

  testWidgets('signing up through a link: the confirmation email carries the invite', (tester) async {
    final server = FakeFamilyServer();
    final app = await pumpApp(tester, requireSignIn: true, client: server.client, link: link);
    await tester.enterText(find.byKey(const Key('acctName')), 'Mali');
    await tester.enterText(find.byKey(const Key('acctEmail')), 'mali@example.com');
    await tester.enterText(find.byKey(const Key('acctPassword')), 'password123');
    await tester.enterText(find.byKey(const Key('acctPassword2')), 'password123');
    await tapKey(tester, 'acctSubmit', wait: const Duration(seconds: 2));

    expect(find.byKey(const Key('checkEmail')), findsOneWidget);
    final signUp = server.calls.firstWhere((c) => c.$2 == '/api/auth/sign-up/email');
    expect(signUp.$3!['callbackURL'], '/?verified=1&invite=tok123');
    expect(signUp.$3!['invite'], 'tok123', reason: 'the server remembers it on the account');
    expect(app.sync.pendingInvite, 'tok123', reason: 'still waiting to join');
    await drain(tester);
  });

  testWidgets('the confirmation link opened in another browser still joins the family', (tester) async {
    // A browser that never saw the invite link (empty storage).
    final server = FakeFamilyServer();
    final app = await pumpApp(tester, requireSignIn: true, client: server.client, link: Uri.parse('https://tree.hvd.app/?verified=1&invite=tok123'));
    expect(find.byKey(const Key('inviteCard')), findsOneWidget);
    expect(find.byKey(const Key('acctName')), findsNothing, reason: 'starts on sign in');

    await tester.enterText(find.byKey(const Key('acctEmail')), 'mali@example.com');
    await tester.enterText(find.byKey(const Key('acctPassword')), 'password123');
    await tapKey(tester, 'acctSubmit', wait: const Duration(seconds: 2));

    expect(find.byKey(const Key('homeScreen')), findsOneWidget);
    expect(server.called('POST', '/api/invites/tok123/accept'), isTrue);
    expect(server.called('POST', '/api/families'), isFalse, reason: 'no empty family of my own');
    expect(app.sync.familyId, 1);
    expect(app.family.me?.name, 'มะลิ');
    await drain(tester);
  });

  testWidgets('signed up through a link elsewhere, then signs in on the app: joins the family', (tester) async {
    // The app never saw the link; the server remembered it at sign-up.
    final server = FakeFamilyServer(reserved: true);
    final app = await pumpApp(tester, requireSignIn: true, client: server.client);
    await tapKey(tester, 'acctToggle');
    await tester.enterText(find.byKey(const Key('acctEmail')), 'mali@example.com');
    await tester.enterText(find.byKey(const Key('acctPassword')), 'password123');
    await tapKey(tester, 'acctSubmit', wait: const Duration(seconds: 2));

    expect(find.byKey(const Key('homeScreen')), findsOneWidget);
    expect(server.called('POST', '/api/invites/claim'), isTrue);
    expect(server.called('POST', '/api/families'), isFalse, reason: 'no empty family of my own');
    expect(app.sync.familyId, 1);
    expect(app.sync.role, 'editor');
    expect(app.family.me?.name, 'มะลิ');
    await drain(tester);
  });

  testWidgets('opening a link signed in: asks, then switches to that family', (tester) async {
    final server = FakeFamilyServer();
    final app = await pumpApp(tester, requireSignIn: true, client: server.client, link: link, setup: (s) {
      s.sync.account = (token: 't', id: 'u-mali', name: 'Mali', email: 'mali@example.com');
      s.sync.familyId = 2;
    });
    expect(find.byKey(const Key('joinNow')), findsOneWidget);
    expect(find.byKey(const Key('inviteCard')), findsOneWidget);
    await tapKey(tester, 'joinNow', wait: const Duration(seconds: 2));

    expect(find.byKey(const Key('joinedNotice')), findsOneWidget);
    expect(app.sync.familyId, 1);
    expect(app.family.me?.name, 'มะลิ');
    expect(app.family.people.length, 2);
    await drain(tester);
  });

  testWidgets('a used link says so', (tester) async {
    final server = FakeFamilyServer(used: true);
    await pumpApp(tester, requireSignIn: true, client: server.client, link: link);
    expect(find.textContaining('ลิงก์เชิญนี้ถูกใช้ไปแล้ว'), findsOneWidget);
    await drain(tester);
  });
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'sample_family.dart';

import 'helpers.dart';

/// A fake server that confirms emails and resets passwords, recording calls.
class FakeAuthServer {
  FakeAuthServer({this.serverFamily});

  /// The account's tree on the server (null: the account has no family yet).
  final Map<String, dynamic>? serverFamily;
  final calls = <(String, String, Map<String, dynamic>?)>[];
  bool verified = false;
  String password = 'password123';

  late final client = MockClient((req) async {
    final body = req.body.isEmpty ? null : jsonDecode(req.body) as Map<String, dynamic>;
    if (req.url.path != '/api/config') calls.add((req.method, req.url.path, body));
    http.Response json(int status, Object j, [Map<String, String> h = const {}]) =>
        http.Response(jsonEncode(j), status, headers: {'content-type': 'application/json', ...h});
    final user = {'id': 'u1', 'name': 'Mali', 'email': 'mali@example.com'};
    switch (req.url.path) {
      case '/api/config':
        return json(200, {'emailVerification': true, 'passwordReset': true});
      case '/api/auth/sign-up/email':
        return json(200, {'token': null, 'user': user}); // confirmation needed: no session
      case '/api/auth/sign-in/email':
        if (body!['password'] != password) return json(401, {'code': 'INVALID_EMAIL_OR_PASSWORD'});
        if (!verified) return json(403, {'code': 'EMAIL_NOT_VERIFIED', 'message': 'Email not verified'});
        return json(200, {'token': 't', 'user': user}, {'set-auth-token': 'tok'});
      case '/api/auth/request-password-reset':
        return json(200, {'status': true});
      case '/api/auth/reset-password':
        if (body!['token'] != 'good') return json(400, {'code': 'INVALID_TOKEN'});
        password = body['newPassword'] as String;
        return json(200, {'status': true});
      case '/api/families':
        if (req.method == 'GET') {
          return json(200, serverFamily == null ? [] : [{'id': 1, 'name': 'Mali', 'version': 3, 'role': 'owner'}]);
        }
        return json(201, {'id': 1, 'name': 'Mali', 'version': 0, 'role': 'owner'});
      case '/api/families/1':
        if (req.method == 'PUT') return json(200, {'version': 4});
        return json(200, {'id': 1, 'name': 'Mali', 'version': 3, 'role': 'owner', ...serverFamily!});
      case '/api/progress':
        return json(200, {});
    }
    return json(404, {'error': 'not_found'});
  });
}

void main() {
  testWidgets('sign-up asks to confirm the email; signing in before that explains why not', (tester) async {
    final server = FakeAuthServer();
    await pumpApp(tester, requireSignIn: true, client: server.client);
    await tester.enterText(find.byKey(const Key('acctName')), 'Mali');
    await tester.enterText(find.byKey(const Key('acctEmail')), 'mali@example.com');
    await tester.enterText(find.byKey(const Key('acctPassword')), 'password123');

    // The two passwords must match before anything is sent.
    await tester.enterText(find.byKey(const Key('acctPassword2')), 'password12');
    await tapKey(tester, 'acctSubmit');
    expect(find.byKey(const Key('acctError')), findsOneWidget);
    expect(server.calls, isEmpty);

    // The eye shows and hides what was typed.
    bool hidden(String key) => tester.widget<TextField>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField))).obscureText;
    expect(hidden('acctPassword2'), isTrue);
    await tapKey(tester, 'acctPassword2Eye');
    expect(hidden('acctPassword2'), isFalse);
    expect(hidden('acctPassword'), isTrue, reason: 'each box has its own eye');
    await tapKey(tester, 'acctPassword2Eye');
    expect(hidden('acctPassword2'), isTrue);

    await tester.enterText(find.byKey(const Key('acctPassword2')), 'password123');
    await tapKey(tester, 'acctSubmit');

    expect(find.byKey(const Key('checkEmail')), findsOneWidget);
    expect(find.textContaining('mali@example.com'), findsOneWidget);
    expect(server.calls.single.$3!['callbackURL'], '/?verified=1');
    expect(find.byKey(const Key('homeScreen')), findsNothing, reason: 'no session until confirmed');

    await tapKey(tester, 'backToSignIn');
    expect(find.byKey(const Key('acctName')), findsNothing, reason: 'back on sign in, not sign up');
    await tester.enterText(find.byKey(const Key('acctEmail')), 'mali@example.com');
    await tester.enterText(find.byKey(const Key('acctPassword')), 'password123');
    await tapKey(tester, 'acctSubmit');
    expect(find.byKey(const Key('acctError')), findsOneWidget);
    expect(find.textContaining('ยังไม่ได้ยืนยันอีเมล'), findsOneWidget);

    // After opening the link, signing in works.
    server.verified = true;
    await tapKey(tester, 'acctSubmit', wait: const Duration(seconds: 2));
    expect(find.byKey(const Key('homeScreen')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('signing in when both this device and the server have a tree asks which to keep, then stays signed in',
      (tester) async {
    final server = FakeAuthServer(serverFamily: buildSampleFamily().toJson())..verified = true;
    final app = await pumpApp(tester, requireSignIn: true, client: server.client, setup: (s) {
      // A different tree made on this device before signing in.
      final local = buildSampleFamily();
      local.people.remove(local.people.keys.last);
      s.family = local;
    });
    await tapKey(tester, 'acctToggle'); // sign in
    await tester.enterText(find.byKey(const Key('acctEmail')), 'mali@example.com');
    await tester.enterText(find.byKey(const Key('acctPassword')), 'password123');
    await tapKey(tester, 'acctSubmit', wait: const Duration(seconds: 2));

    // Still on the sign-in screen while the question is open.
    expect(find.byKey(const Key('chooseDownload')), findsOneWidget);
    expect(find.byKey(const Key('homeScreen')), findsNothing);
    await tapKey(tester, 'chooseDownload', wait: const Duration(seconds: 2));

    expect(find.byKey(const Key('homeScreen')), findsOneWidget, reason: 'signed in, not sent back to the sign-in page');
    expect(find.byKey(const Key('welcomeScreen')), findsNothing);
    expect(app.sync.signedIn, isTrue);
    expect(app.family.people.length, buildSampleFamily().people.length, reason: 'downloaded the server tree');
    await drain(tester);
  });

  testWidgets('forgot password sends a reset link', (tester) async {
    final server = FakeAuthServer();
    await pumpApp(tester, requireSignIn: true, client: server.client);
    await tapKey(tester, 'acctToggle'); // to sign in
    await tester.enterText(find.byKey(const Key('acctEmail')), 'mali@example.com');
    await tapKey(tester, 'acctForgot');
    expect(tester.widget<TextField>(find.byKey(const Key('forgotEmail'))).controller!.text, 'mali@example.com',
        reason: 'the email typed in the form is carried over');
    await tapKey(tester, 'forgotSend');
    expect(find.byKey(const Key('resetSent')), findsOneWidget);
    final call = server.calls.single;
    expect(call.$2, '/api/auth/request-password-reset');
    expect(call.$3, {'email': 'mali@example.com', 'redirectTo': '/reset-password'});
    await tapKey(tester, 'forgotClose');
    expect(find.byKey(const Key('resetSent')), findsNothing);
    await drain(tester);
  });

  testWidgets('no "forgot password" when the server cannot send email', (tester) async {
    await pumpApp(tester, requireSignIn: true, client: MockClient((_) async => http.Response('{"emailVerification":false,"passwordReset":false}', 200)));
    await tapKey(tester, 'acctToggle');
    expect(find.byKey(const Key('acctForgot')), findsNothing);
    await drain(tester);
  });

  testWidgets('the reset link opens a new-password page, then sign in', (tester) async {
    final server = FakeAuthServer()..verified = true;
    await pumpApp(tester, requireSignIn: true, client: server.client, link: Uri.parse('https://tree.hvd.app/reset-password?token=good'));
    expect(find.byKey(const Key('resetScreen')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('resetPassword1')), 'new-password-1');
    await tester.enterText(find.byKey(const Key('resetPassword2')), 'something-else');
    await tapKey(tester, 'resetSave');
    expect(find.text('รหัสผ่านสองช่องไม่ตรงกัน'), findsOneWidget);
    expect(server.calls, isEmpty);

    await tester.enterText(find.byKey(const Key('resetPassword2')), 'new-password-1');
    await tapKey(tester, 'resetSave');
    expect(find.byKey(const Key('passwordChanged')), findsOneWidget);
    expect(server.calls.single.$3, {'token': 'good', 'newPassword': 'new-password-1'});
    expect(server.password, 'new-password-1');

    await tapKey(tester, 'resetGoSignIn');
    expect(find.byKey(const Key('welcomeScreen')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('an expired reset link says so', (tester) async {
    final server = FakeAuthServer();
    await pumpApp(tester, requireSignIn: true, client: server.client, link: Uri.parse('https://tree.hvd.app/reset-password?token=old'));
    await tester.enterText(find.byKey(const Key('resetPassword1')), 'new-password-1');
    await tester.enterText(find.byKey(const Key('resetPassword2')), 'new-password-1');
    await tapKey(tester, 'resetSave');
    expect(find.byKey(const Key('resetError')), findsOneWidget);
    expect(find.textContaining('หมดอายุ'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('links back from the email show a notice on the sign-in screen', (tester) async {
    await pumpApp(tester, requireSignIn: true, link: Uri.parse('https://tree.hvd.app/?verified=1'));
    expect(find.byKey(const Key('acctNotice')), findsOneWidget);
    expect(find.text('ยืนยันอีเมลเรียบร้อย เข้าสู่ระบบได้เลย'), findsOneWidget);
    expect(find.byKey(const Key('acctName')), findsNothing, reason: 'starts on sign in');
    await drain(tester);

    await pumpApp(tester, requireSignIn: true, link: Uri.parse('https://tree.hvd.app/?error=INVALID_TOKEN'));
    expect(find.textContaining('ลิงก์ยืนยันไม่ถูกต้อง'), findsOneWidget);
    await drain(tester);

    await pumpApp(tester, requireSignIn: true, link: Uri.parse('https://tree.hvd.app/reset-password?error=INVALID_TOKEN'));
    expect(find.byKey(const Key('resetScreen')), findsNothing);
    expect(find.textContaining('หมดอายุ'), findsOneWidget);
    await drain(tester);
  });
}

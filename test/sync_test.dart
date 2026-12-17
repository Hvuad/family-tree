// Runs against the real server. Start it on the test database first:
//   cd server && pnpm test:server        (port 8798)
// Skipped when the server isn't reachable.
import 'dart:io';

import 'package:family_tree/models/family.dart';
import 'package:family_tree/models/person.dart';
import 'package:family_tree/state/app_state.dart';
import 'package:family_tree/sync/api.dart';
import 'package:family_tree/sync/sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final server = Platform.environment['SYNC_TEST_SERVER'] ?? 'http://127.0.0.1:8798';
final run = DateTime.now().microsecondsSinceEpoch;
var n = 0;
String email(String who) => '$who-$run-${n++}@example.com';

Future<bool> serverUp() async {
  try {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    final r = await (await c.getUrl(Uri.parse('$server/api/health'))).close();
    c.close();
    return r.statusCode == 200;
  } catch (_) {
    return false;
  }
}

/// A "device": its own app state and storage.
Future<AppState> device() async {
  SharedPreferences.setMockInitialValues({});
  final a = AppState(syncPoll: null, syncDelay: const Duration(milliseconds: 1));
  await a.load();
  return a;
}

Future<void> signUp(AppState a, String mail, {String name = 'Ton', bool upload = true}) => a.sync.signIn(
      server: server,
      email: mail,
      password: 'password123',
      name: name,
      chooseUpload: () async => upload,
    );

Future<void> signIn(AppState a, String mail, {bool upload = false}) => a.sync.signIn(
      server: server,
      email: mail,
      password: 'password123',
      chooseUpload: () async => upload,
    );

void buildSmall(Family f) {
  final me = f.add('ต้น', Gender.male, birthYear: 1995);
  f.addFather(me, 'พ่อ', birthYear: 1965);
}

void main() async {
  final up = await serverUp();
  final skip = up ? false : 'server not running at $server (cd server && pnpm test:server)';

  test('sign up uploads this device\'s tree; another device downloads it', () async {
    final mail = email('ton');
    final a = await device();
    a.editFamily(buildSmall);
    await signUp(a, mail);
    expect(a.sync.signedIn, isTrue);
    expect(a.sync.version, 1);
    expect(a.sync.status, SyncStatus.idle);

    final b = await device();
    await signIn(b, mail);
    expect(b.family.people.values.map((p) => p.name).toSet(), {'ต้น', 'พ่อ'});
    expect(b.family.me?.name, 'ต้น');
  }, skip: skip);

  test('edits sync between devices and history says who changed what', () async {
    final mail = email('ton');
    final a = await device();
    a.editFamily(buildSmall);
    await signUp(a, mail);
    final b = await device();
    await signIn(b, mail);

    b.editFamily((f) => f.addMother(f.me!, 'แม่'));
    await b.sync.syncNow();
    expect(b.sync.version, 2);

    await a.sync.syncNow(); // pull
    expect(a.family.people.values.any((p) => p.name == 'แม่'), isTrue);

    final h = await a.sync.api.history(a.sync.familyId!);
    expect(h.map((r) => r.version), [2, 1]);
    expect(h.first.byName, 'Ton');
    expect(h.first.added.map((p) => p['name']), ['แม่']);
  }, skip: skip);

  test('conflict: the later save is refused and the server copy is loaded', () async {
    final mail = email('ton');
    final a = await device();
    a.editFamily(buildSmall);
    await signUp(a, mail);
    final b = await device();
    await signIn(b, mail);

    a.editFamily((f) => f.me!.name = 'ต้นA');
    await a.sync.syncNow();
    b.editFamily((f) => f.me!.name = 'ต้นB');
    await b.sync.syncNow();

    expect(b.sync.lastNotice, 'conflict');
    expect(b.family.me!.name, 'ต้นA');
    expect(b.sync.version, a.sync.version);
  }, skip: skip);

  test('revert restores an old version as a new one', () async {
    final mail = email('ton');
    final a = await device();
    a.editFamily(buildSmall);
    await signUp(a, mail);
    a.editFamily((f) => f.remove(f.father(f.me!)!.id));
    await a.sync.syncNow();
    expect(a.family.people, hasLength(1));

    await a.sync.revertTo(1);
    expect(a.sync.version, 3);
    expect(a.family.people.values.map((p) => p.name).toSet(), {'ต้น', 'พ่อ'});
    final h = await a.sync.api.history(a.sync.familyId!);
    expect(h.first.isRevert, isTrue);
    expect(h.first.revertedFrom, 1);
  }, skip: skip);

  test('shared family: viewers see updates, keep their own "me" and never push', () async {
    final ownerMail = email('owner'), cousinMail = email('cousin');
    final owner = await device();
    owner.editFamily((f) {
      final me = f.add('ต้น', Gender.male, birthYear: 1995);
      final dad = f.addFather(me, 'พ่อ');
      final uncle = f.addSibling(dad, 'ลุง', Gender.male, birthYear: 1960);
      f.addChild(uncle, 'เก่ง', Gender.male, birthYear: 1990);
    });
    await signUp(owner, ownerMail);

    // The cousin signs up on an empty device (gets an empty family of their own),
    // then is given view access to the owner's tree.
    final cousin = await device();
    await signUp(cousin, cousinMail, name: 'Keng');
    await owner.sync.api.addMember(owner.sync.familyId!, cousinMail, 'viewer');
    await cousin.sync.signOut();
    await signIn(cousin, cousinMail);
    expect(cousin.sync.role, 'viewer', reason: 'the shared tree with people is preferred over an empty own one');
    expect(cousin.sync.canEdit, isFalse);
    expect(cousin.family.people.keys.toSet(), owner.family.people.keys.toSet());

    // Cousin picks their own "me"; it isn't pushed.
    final keng = cousin.family.people.values.firstWhere((p) => p.name == 'เก่ง');
    cousin.editFamily((f) => f.meId = keng.id);
    final v = cousin.sync.version;
    await cousin.sync.syncNow();
    expect(cousin.sync.version, v);

    // Owner adds someone: the cousin sees it and still is เก่ง.
    owner.editFamily((f) => f.addMother(f.me!, 'แม่'));
    await owner.sync.syncNow();
    await cousin.sync.syncNow();
    expect(cousin.family.people, hasLength(owner.family.people.length));
    expect(cousin.family.people.values.any((p) => p.name == 'แม่'), isTrue);
    expect(cousin.family.meId, keng.id);
    expect(owner.family.me!.name, 'ต้น');

    final members = await owner.sync.api.members(owner.sync.familyId!);
    expect(members.map((m) => m['role']), ['owner', 'viewer']);
  }, skip: skip);

  test('invite link: a relative signs up through it and is that person in the tree', () async {
    final owner = await device();
    owner.editFamily((f) {
      final me = f.add('ต้น', Gender.male, birthYear: 1995);
      f.addSpouse(me, 'มะลิ');
    });
    await signUp(owner, email('owner'));
    final mali = owner.family.people.values.firstWhere((p) => p.name == 'มะลิ');
    // A person added just now is saved before the link is made.
    owner.editFamily((f) => f.addChild(f.me!, 'ลูก', Gender.female));
    final kid = owner.family.people.values.firstWhere((p) => p.name == 'ลูก');
    final kidLink = await owner.sync.createInvite(kid.id, 'viewer');
    expect(kidLink, startsWith('$server/join?invite='));

    final link = await owner.sync.createInvite(mali.id, 'editor');
    final token = Uri.parse(link).queryParameters['invite']!;
    final info = await Api(server).invite(token);
    expect(info, {'familyName': 'Ton', 'personName': 'มะลิ', 'invitedBy': 'Ton', 'role': 'editor', 'status': 'ok'});

    // A new device opens the link, then creates an account.
    final phone = await device();
    await phone.sync.setPendingInvite(token);
    await signUp(phone, email('mali'), name: 'Mali');
    expect(phone.sync.familyId, owner.sync.familyId);
    expect(phone.sync.role, 'editor');
    expect(phone.family.me!.name, 'มะลิ');
    expect(phone.family.people.length, owner.family.people.length);
    expect(phone.sync.pendingInvite, isNull);

    // She edits; the owner sees it and is still ต้น.
    phone.editFamily((f) => f.me!.birthYear = 1997);
    await phone.sync.syncNow();
    await owner.sync.syncNow();
    expect(owner.family[mali.id]!.birthYear, 1997);
    expect(owner.family.me!.name, 'ต้น');

    // The link worked once.
    final other = await device();
    await other.sync.setPendingInvite(token);
    await signUp(other, email('other'), name: 'Other');
    expect(other.sync.lastNotice, 'invite:invite_used');
    expect(other.sync.familyId, isNot(owner.sync.familyId));
  }, skip: skip);

  test('progress merges across devices', () async {
    final mail = email('ton');
    final a = await device();
    a.recordAnswer(correct: true, cardKey: 'F', lang: TermLang.teochew);
    await signUp(a, mail);
    final b = await device();
    b.recordAnswer(correct: true, cardKey: 'M', lang: TermLang.teochew);
    await signIn(b, mail);
    expect(b.cards, containsAll(['F', 'M']));
    await a.sync.syncNow();
  }, skip: skip);

  test('wrong password and unreachable server give clear errors', () async {
    final mail = email('ton');
    final a = await device();
    await signUp(a, mail);
    final b = await device();
    expect(
      () => b.sync.signIn(server: server, email: mail, password: 'wrong-password', chooseUpload: () async => false),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    expect(
      () => b.sync.signIn(server: 'http://127.0.0.1:1', email: mail, password: 'x', chooseUpload: () async => false),
      throwsA(isA<ApiException>().having((e) => e.offline, 'offline', isTrue)),
    );
    expect(b.sync.signedIn, isFalse);
  }, skip: skip);
}

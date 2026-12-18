import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/custom_term.dart';

/// An error response from the server (or no connection: status 0).
class ApiException implements Exception {
  ApiException(this.status, this.code, [this.body]);
  final int status;
  final String code;
  final Map<String, dynamic>? body;

  bool get offline => status == 0;
  bool get conflict => status == 409 && code == 'conflict';
  bool get unauthorized => status == 401;

  @override
  String toString() => 'ApiException($status, $code)';
}

/// A signed-in user.
typedef Account = ({String token, String id, String name, String email});

/// One saved version in a family's history.
class Revision {
  Revision(this.json);
  final Map<String, dynamic> json;

  int get version => json['version'] as int;
  bool get isRevert => json['action'] == 'revert';
  int? get revertedFrom => json['revertedFrom'] as int?;
  int get peopleCount => json['peopleCount'] as int;
  DateTime get createdAt => DateTime.parse(json['createdAt'] as String).toLocal();
  String get byName => (json['by'] as Map?)?['name'] as String? ?? '?';
  String get byEmail => (json['by'] as Map?)?['email'] as String? ?? '';

  List<Map<String, dynamic>> _list(String k) => [
        for (final e in ((json['changes'] as Map)[k] as List? ?? const [])) Map<String, dynamic>.from(e as Map),
      ];
  List<Map<String, dynamic>> get added => _list('added');
  List<Map<String, dynamic>> get removed => _list('removed');
  List<Map<String, dynamic>> get changed => _list('changed');
}

/// Talks to the family-tree server (server/ in this repo).
class Api {
  Api(String baseUrl, {this.token, http.Client? client})
      : baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
        _http = client ?? http.Client();

  final String baseUrl;
  String? token;
  final http.Client _http;

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final req = http.Request(method, Uri.parse('$baseUrl$path'));
    if (token != null) req.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['content-type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 30)));
    } catch (_) {
      throw ApiException(0, 'offline');
    }
    final text = utf8.decode(res.bodyBytes);
    final data = text.isEmpty ? null : jsonDecode(text);
    if (res.statusCode >= 400) {
      final m = data is Map ? Map<String, dynamic>.from(data) : null;
      throw ApiException(res.statusCode, (m?['error'] ?? m?['code'] ?? 'error').toString(), m);
    }
    final t = res.headers['set-auth-token'];
    if (t != null && t.isNotEmpty) token = t;
    return data;
  }

  Account _account(dynamic j) {
    final u = (j as Map)['user'] as Map;
    return (token: token!, id: u['id'] as String, name: u['name'] as String, email: u['email'] as String);
  }

  // ---- auth

  /// Creates an account. When the server confirms emails first, there is no
  /// session yet: throws [ApiException] with code `VERIFY_EMAIL_SENT`.
  /// [invite]: an invite link being followed. It rides along in the
  /// confirmation link, which is often opened in another browser or app.
  Future<Account> signUp(String name, String email, String password, {String? invite}) async {
    token = null;
    final j = await _send('POST', '/api/auth/sign-up/email', {
      'name': name,
      'email': email,
      'password': password,
      // Where the confirmation link lands (the web app shows a notice).
      'callbackURL': invite == null ? '/?verified=1' : '/?verified=1&invite=${Uri.encodeQueryComponent(invite)}',
      // The server remembers it on the account: the first sign-in joins.
      'invite': ?invite,
    });
    if (token == null) throw ApiException(200, 'VERIFY_EMAIL_SENT');
    return _account(j);
  }

  /// What the server offers: {emailVerification, passwordReset}.
  Future<Map<String, dynamic>> config() async => Map<String, dynamic>.from(await _send('GET', '/api/config'));

  /// Emails a reset link (if the address has an account; the answer is the
  /// same either way). The link opens the web app's /reset-password page.
  Future<void> requestPasswordReset(String email) =>
      _send('POST', '/api/auth/request-password-reset', {'email': email, 'redirectTo': '/reset-password'});

  /// Sets a new password with the token from a reset link.
  Future<void> resetPassword(String resetToken, String newPassword) =>
      _send('POST', '/api/auth/reset-password', {'token': resetToken, 'newPassword': newPassword});

  Future<Account> signIn(String email, String password) async =>
      _account(await _send('POST', '/api/auth/sign-in/email', {'email': email, 'password': password}));
  Future<void> signOut() => _send('POST', '/api/auth/sign-out', {});
  Future<Map<String, dynamic>> me() async => Map<String, dynamic>.from(await _send('GET', '/api/me'));

  // ---- families
  Future<List<Map<String, dynamic>>> families() async =>
      [for (final f in await _send('GET', '/api/families') as List) Map<String, dynamic>.from(f as Map)];
  Future<Map<String, dynamic>> createFamily(String name) async =>
      Map<String, dynamic>.from(await _send('POST', '/api/families', {'name': name}));
  Future<Map<String, dynamic>> family(int id) async => Map<String, dynamic>.from(await _send('GET', '/api/families/$id'));

  /// Returns the new version. Throws a conflict [ApiException] when [baseVersion] is stale.
  Future<int> saveFamily(int id, int baseVersion, Map<String, dynamic> familyJson) async {
    final r = await _send('PUT', '/api/families/$id', {
      'baseVersion': baseVersion,
      'meId': familyJson['meId'],
      'people': familyJson['people'],
    });
    return (r as Map)['version'] as int;
  }

  Future<List<Revision>> history(int id, {int limit = 50, int? before}) async => [
        for (final r in await _send('GET', '/api/families/$id/history?limit=$limit${before == null ? '' : '&before=$before'}') as List)
          Revision(Map<String, dynamic>.from(r as Map)),
      ];
  Future<Map<String, dynamic>> revision(int id, int version) async =>
      Map<String, dynamic>.from(await _send('GET', '/api/families/$id/history/$version'));
  Future<int> revert(int id, int version, int baseVersion) async =>
      ((await _send('POST', '/api/families/$id/revert', {'version': version, 'baseVersion': baseVersion})) as Map)['version'] as int;

  Future<List<Map<String, dynamic>>> members(int id) async =>
      [for (final m in await _send('GET', '/api/families/$id/members') as List) Map<String, dynamic>.from(m as Map)];
  Future<void> addMember(int id, String email, String role) => _send('POST', '/api/families/$id/members', {'email': email, 'role': role});
  Future<void> removeMember(int id, String userId) => _send('DELETE', '/api/families/$id/members/$userId');

  // ---- progress
  // ---- invite links (join a family as one person in the tree)
  /// A one-time link token for [personId] (owner only).
  Future<String> createInvite(int familyId, String personId, String role) async =>
      ((await _send('POST', '/api/families/$familyId/invites', {'personId': personId, 'role': role})) as Map)['token'] as String;

  /// { familyName, personName, invitedBy, role, status: ok | used | expired }; no sign-in needed.
  Future<Map<String, dynamic>> invite(String token) async =>
      Map<String, dynamic>.from(await _send('GET', '/api/invites/${Uri.encodeComponent(token)}'));

  /// Joins: { id, name, version, role, meId }.
  Future<Map<String, dynamic>> acceptInvite(String token) async =>
      Map<String, dynamic>.from(await _send('POST', '/api/invites/${Uri.encodeComponent(token)}/accept', {}));

  /// Joins families whose invite links this account signed up through.
  /// Returns the family joined last, or null.
  Future<Map<String, dynamic>?> claimInvites() async {
    final j = await _send('POST', '/api/invites/claim', {});
    final joined = (j as Map)['joined'];
    return joined == null ? null : Map<String, dynamic>.from(joined as Map);
  }

  // ---- glossary (terms added by users)
  Future<List<CustomTerm>> glossary() async =>
      [for (final t in await _send('GET', '/api/glossary') as List) CustomTerm.fromJson(Map<String, dynamic>.from(t as Map))];
  Future<CustomTerm> addTerm(CustomTerm t) async =>
      CustomTerm.fromJson(Map<String, dynamic>.from(await _send('POST', '/api/glossary', {'key': t.key, ...t.toJson()})));
  Future<CustomTerm> updateTerm(CustomTerm t) async =>
      CustomTerm.fromJson(Map<String, dynamic>.from(await _send('PATCH', '/api/glossary/${Uri.encodeComponent(t.key)}', t.toJson())));
  Future<void> deleteTerm(String key) => _send('DELETE', '/api/glossary/${Uri.encodeComponent(key)}');

  Future<Map<String, dynamic>> progress() async => Map<String, dynamic>.from(await _send('GET', '/api/progress'));
  Future<Map<String, dynamic>> putProgress(Map<String, dynamic> p) async =>
      Map<String, dynamic>.from(await _send('PUT', '/api/progress', p));
}

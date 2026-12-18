import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/family.dart';
import 'api.dart';

enum SyncStatus { signedOut, idle, syncing, offline, error }

/// What the app gives the sync controller: read and replace the real family
/// and the game progress.
abstract interface class SyncHost {
  Family get syncFamily;
  void applyServerFamily(Family f);
  Map<String, dynamic> get progressJson;
  void applyServerProgress(Map<String, dynamic> p);
}

/// Signs in to the server and keeps this device's family and progress in sync.
///
/// - Local edits are pushed after [pushDelay] with the version they were based
///   on. If someone else saved first (409), the server copy is pulled and
///   [lastNotice] says so; the server keeps every version, so nothing is lost
///   for good.
/// - While idle, other members' changes are pulled every [pollEvery].
/// - Viewers never push.
class SyncController extends ChangeNotifier {
  SyncController(this.host, {this.client, this.pushDelay = const Duration(milliseconds: 1500), this.pollEvery = const Duration(seconds: 30)});

  final SyncHost host;

  /// HTTP client (a fake one in tests).
  final http.Client? client;
  final Duration pushDelay;

  /// Null turns polling off (tests).
  final Duration? pollEvery;

  /// Web: the site's own origin (the API is served from the same host).
  /// Apps: tree.hvd.app, or a local server in debug builds. Override with
  /// `--dart-define=API_URL=...`.
  static final defaultServer = kIsWeb
      ? Uri.base.origin
      : const String.fromEnvironment('API_URL', defaultValue: kDebugMode ? 'http://localhost:8787' : 'https://tree.hvd.app');

  String serverUrl = defaultServer;
  Account? account;
  int? familyId;
  String familyName = '';
  String role = 'owner';
  int version = 0;
  SyncStatus status = SyncStatus.signedOut;
  DateTime? lastSynced;

  /// A short message for the user: 'conflict', 'error:<code>' or null.
  String? lastNotice;

  /// An invite link this device opened that is not used yet. Kept across
  /// restarts (e.g. while the new account's email is being confirmed), and
  /// used at the next sign-in.
  String? pendingInvite;

  bool _familyDirty = false, _progressDirty = false;
  Timer? _pushTimer, _pollTimer;
  bool _busy = false;
  SharedPreferences? _prefs;

  /// True between a successful password check and the end of linking this
  /// device to the account's family (which may ask "upload or download?").
  bool _linking = false;

  /// Signed in and linked. While linking, the sign-in screen stays up: it is
  /// where the upload/download question is asked, and where errors show.
  bool get signedIn => account != null && !_linking;
  bool get canEdit => role != 'viewer';
  bool get hasPending => _familyDirty || _progressDirty;

  Api get api => Api(serverUrl, token: account?.token, client: client);

  // ---------------------------------------------------------------- storage

  Future<void> load(SharedPreferences p) async {
    _prefs = p;
    pendingInvite = p.getString('invite');
    final s = p.getString('sync');
    if (s == null) return;
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      // A session from another server (an older build, or a dev build) is
      // not valid here: start signed out.
      final a = j['account'] as Map?;
      if (a != null && (j['serverUrl'] as String? ?? defaultServer) == serverUrl) {
        account = (token: a['token'] as String, id: a['id'] as String, name: a['name'] as String, email: a['email'] as String);
        familyId = j['familyId'] as int?;
        familyName = j['familyName'] as String? ?? '';
        role = j['role'] as String? ?? 'owner';
        version = j['version'] as int? ?? 0;
        _familyDirty = j['familyDirty'] as bool? ?? false;
        _progressDirty = j['progressDirty'] as bool? ?? false;
        status = SyncStatus.idle;
        _startPolling();
        // Push anything left over from last time, then catch up.
        unawaited(syncNow());
      }
    } catch (e) {
      debugPrint('sync load failed: $e');
    }
  }

  Future<void> _store() async {
    final p = _prefs ??= await SharedPreferences.getInstance();
    final a = account;
    await p.setString(
        'sync',
        jsonEncode({
          'serverUrl': serverUrl,
          'account': a == null ? null : {'token': a.token, 'id': a.id, 'name': a.name, 'email': a.email},
          'familyId': familyId,
          'familyName': familyName,
          'role': role,
          'version': version,
          'familyDirty': _familyDirty,
          'progressDirty': _progressDirty,
        }));
  }

  void _set(SyncStatus s, {String? notice}) {
    status = s;
    if (notice != null) lastNotice = notice;
    notifyListeners();
    unawaited(_store());
  }

  // ---------------------------------------------------------------- sign in

  /// Signs in (or up, when [name] is given), then links this device to the
  /// user's family. [chooseUpload] is asked only when both this device and the
  /// server have a different, non-empty tree: true uploads this device's tree
  /// as a new version (the server's stays in history), false downloads.
  Future<void> signIn({
    String? server,
    required String email,
    required String password,
    String? name,
    required Future<bool> Function() chooseUpload,
  }) async {
    serverUrl = server == null || server.trim().isEmpty ? defaultServer : server.trim();
    final a = Api(serverUrl, client: client);
    account = name == null ? await a.signIn(email.trim(), password) : await a.signUp(name.trim(), email.trim(), password, invite: pendingInvite);
    _linking = true;
    status = SyncStatus.syncing;
    notifyListeners();
    try {
      int? joinedId;
      if (pendingInvite case final token?) {
        try {
          joinedId = (await api.acceptInvite(token))['id'] as int;
        } on ApiException catch (e) {
          if (e.offline) rethrow;
          lastNotice = 'invite:${e.code}'; // used, expired or own family: sign in as usual
        }
        await setPendingInvite(null);
      } else {
        // Signed up through a link somewhere else (another browser, before
        // installing the app): the server remembered it.
        try {
          joinedId = (await api.claimInvites())?['id'] as int?;
        } on ApiException catch (e) {
          if (e.offline) rethrow; // an older server without it: carry on
        }
      }
      await _attachFamily(chooseUpload, joinId: joinedId);
      _progressDirty = true;
      await _pushProgress();
      _linking = false;
      lastSynced = DateTime.now();
      _set(SyncStatus.idle);
      _startPolling();
    } catch (e) {
      _linking = false;
      account = null;
      familyId = null;
      _set(SyncStatus.signedOut);
      rethrow;
    }
  }

  Future<void> _attachFamily(Future<bool> Function() chooseUpload, {int? joinId}) async {
    final a = api;
    final list = await a.families();
    final local = host.syncFamily;
    if (joinId != null) {
      // Joined through an invite link: show that family. A tree made on this
      // device first is kept on the server as the user's own family.
      final hasOwn = list.any((f) => f['role'] == 'owner' && (f['version'] as int? ?? 0) > 0);
      if (local.people.isNotEmpty && !hasOwn) {
        final own = await a.createFamily(account!.name.isEmpty ? 'My family' : account!.name);
        await a.saveFamily(own['id'] as int, 0, local.toJson());
      }
      _linkTo(list.firstWhere((f) => f['id'] == joinId));
      final server = await a.family(familyId!);
      version = server['version'] as int;
      host.applyServerFamily(Family.fromJson(server));
      _familyDirty = false;
      return;
    }
    if (list.isEmpty) {
      final f = await a.createFamily(account!.name.isEmpty ? 'My family' : account!.name);
      _linkTo(f);
      version = 0;
      if (local.people.isNotEmpty) version = await a.saveFamily(familyId!, 0, local.toJson());
      return;
    }
    // Prefer a family with people in it: mine first, then one shared with me.
    int rank(Map<String, dynamic> f) => ((f['version'] as int? ?? 0) > 0 ? 0 : 2) + (f['role'] == 'owner' ? 0 : 1);
    final pick = ([...list]..sort((x, y) => rank(x).compareTo(rank(y)))).first;
    _linkTo(pick);
    final server = await a.family(familyId!);
    final serverFam = Family.fromJson(server);
    final serverVersion = server['version'] as int;
    final same = jsonEncode(serverFam.toJson()['people']) == jsonEncode(local.toJson()['people']);
    if (local.people.isEmpty || same) {
      version = serverVersion;
      if (serverFam.people.isNotEmpty) host.applyServerFamily(serverFam..meId = serverFam.meId ?? local.meId);
    } else if (serverFam.people.isEmpty || (canEdit && await chooseUpload())) {
      version = await a.saveFamily(familyId!, serverVersion, local.toJson());
    } else {
      version = serverVersion;
      host.applyServerFamily(serverFam);
    }
    _familyDirty = false;
  }

  void _linkTo(Map<String, dynamic> f) {
    familyId = f['id'] as int;
    familyName = f['name'] as String? ?? '';
    role = f['role'] as String? ?? 'owner';
  }

  Future<void> signOut() async {
    try {
      await api.signOut();
    } catch (_) {
      // Signed out locally either way.
    }
    _pushTimer?.cancel();
    _pollTimer?.cancel();
    account = null;
    familyId = null;
    version = 0;
    _familyDirty = _progressDirty = false;
    lastNotice = null;
    _set(SyncStatus.signedOut);
  }

  // ---------------------------------------------------------------- invites

  /// The link an invite was sent as.
  String inviteLink(String token) => '${serverUrl.replaceAll(RegExp(r'/+$'), '')}/join?invite=$token';

  Future<void> setPendingInvite(String? token) async {
    pendingInvite = token;
    final p = _prefs ??= await SharedPreferences.getInstance();
    token == null ? await p.remove('invite') : await p.setString('invite', token);
    notifyListeners();
  }

  /// Makes a link for [personId]. The tree is saved first, so a person added
  /// a moment ago is on the server too.
  Future<String> createInvite(String personId, String role) async {
    await syncNow();
    return inviteLink(await api.createInvite(familyId!, personId, role));
  }

  /// Signed in: joins the invited family and switches this device to it.
  /// This device's tree is already on the server (in the current family).
  Future<void> acceptPendingInvite() async {
    final token = pendingInvite;
    if (token == null || !signedIn) return;
    await syncNow();
    try {
      final joined = await api.acceptInvite(token);
      await setPendingInvite(null);
      _linkTo(joined);
      final j = await api.family(familyId!);
      version = j['version'] as int;
      _familyDirty = false;
      host.applyServerFamily(Family.fromJson(j));
      lastSynced = DateTime.now();
      _set(SyncStatus.idle);
    } on ApiException catch (e) {
      if (!e.offline) await setPendingInvite(null);
      rethrow;
    }
  }

  // ---------------------------------------------------------------- syncing

  void familyChanged() {
    if (!signedIn || !canEdit) return;
    _familyDirty = true;
    _schedulePush();
  }

  void progressChanged() {
    if (!signedIn) return;
    _progressDirty = true;
    _schedulePush();
  }

  void _schedulePush() {
    unawaited(_store());
    _pushTimer?.cancel();
    _pushTimer = Timer(pushDelay, () => unawaited(syncNow()));
  }

  void _startPolling() {
    _pollTimer?.cancel();
    final every = pollEvery;
    if (every == null) return;
    _pollTimer = Timer.periodic(every, (_) {
      if (!_busy) unawaited(syncNow());
    });
  }

  /// Pushes pending changes, then pulls anything newer from the server.
  Future<void> syncNow() async {
    if (!signedIn || familyId == null || _busy) return;
    _busy = true;
    _set(SyncStatus.syncing);
    try {
      if (_familyDirty && canEdit) await _pushFamily();
      await _pushProgress();
      await _pull();
      lastSynced = DateTime.now();
      _set(SyncStatus.idle);
    } on ApiException catch (e) {
      if (e.unauthorized) {
        _busy = false;
        await signOut();
        lastNotice = 'error:unauthorized';
        notifyListeners();
        return;
      }
      _set(e.offline ? SyncStatus.offline : SyncStatus.error, notice: e.offline ? null : 'error:${e.code}');
    } finally {
      _busy = false;
    }
  }

  Future<void> _pushFamily() async {
    _familyDirty = false;
    try {
      version = await api.saveFamily(familyId!, version, host.syncFamily.toJson());
    } on ApiException catch (e) {
      if (e.conflict) {
        // Someone else saved first: take theirs. Ours is not on the server,
        // but the user is told and can redo it.
        version = -1; // force the pull below
        lastNotice = 'conflict';
        return;
      }
      _familyDirty = true;
      rethrow;
    }
  }

  Future<void> _pushProgress() async {
    if (!_progressDirty) return;
    _progressDirty = false;
    try {
      host.applyServerProgress(await api.putProgress(host.progressJson));
    } catch (_) {
      _progressDirty = true;
      rethrow;
    }
  }

  Future<void> _pull() async {
    if (_familyDirty) return; // local edits waiting: don't overwrite them
    final j = await api.family(familyId!);
    role = j['role'] as String? ?? role;
    familyName = j['name'] as String? ?? familyName;
    final v = j['version'] as int;
    if (v != version) {
      version = v;
      host.applyServerFamily(Family.fromJson(j));
    }
  }

  /// Restores [v] as a new version on the server and loads it here.
  Future<void> revertTo(int v) async {
    await syncNow();
    version = await api.revert(familyId!, v, version);
    final j = await api.family(familyId!);
    host.applyServerFamily(Family.fromJson(j));
    _set(SyncStatus.idle);
  }

  @override
  void dispose() {
    _pushTimer?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../i18n.dart';
import '../../state/app_state.dart';
import '../../sync/api.dart';
import '../../sync/sync.dart';
import '../theme.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import 'history_screen.dart';

/// Sign in / sign up, sync status, sharing and history.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = S.of(context);
    return Scaffold(
      body: SkyScene(
        lanterns: false,
        child: SafeArea(
          child: Column(children: [
            GameTopBar(title: s.account),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    if (app.sync.signedIn) _SignedIn(sync: app.sync) else const SignInForm(),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

InputDecoration _field(BuildContext context, String label, IconData icon) => InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: Pal.cinnabar),
      filled: true,
      fillColor: (context.isDark ? Colors.white : Pal.peach).withValues(alpha: .12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );

// ---------------------------------------------------------------- sign in

/// The sign in / create account card, used by the welcome screen (which the
/// app shows until someone signs in) and the account screen.
class SignInForm extends StatefulWidget {
  const SignInForm({super.key, this.startWithSignUp = false, this.notice});
  final bool startWithSignUp;

  /// A line shown above the form (e.g. "email confirmed").
  final String? notice;
  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  late bool _signUp = widget.startWithSignUp;
  bool _busy = false, _showServer = false;
  String? _error;

  /// Set after sign-up when the server emailed a confirmation link.
  String? _sentTo;
  final _server = TextEditingController(), _name = TextEditingController(), _email = TextEditingController(), _password = TextEditingController();

  /// Whether the server can email reset links (asked once; hidden if unsure).
  bool _canReset = false;

  @override
  void initState() {
    super.initState();
    final sync = context.read<AppState>().sync;
    _server.text = sync.serverUrl;
    Api(sync.serverUrl, client: sync.client).config().then((c) {
      if (mounted) setState(() => _canReset = c['passwordReset'] == true);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    for (final c in [_server, _name, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final s = S.of(context);
    final sync = context.read<AppState>().sync;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sync.signIn(
        server: _server.text,
        email: _email.text,
        password: _password.text,
        name: _signUp ? _name.text : null,
        // Only asked while this form is still on screen (see SyncController.signedIn).
        chooseUpload: () async =>
            mounted &&
            (await showDialog<bool>(
              context: context,
              barrierDismissible: false,
              builder: (d) => AlertDialog(
                title: Text(s.uploadOrDownload, style: Fonts.display(19)),
                content: Text(s.uploadOrDownloadBody, style: Fonts.body(15)),
                actions: [
                  TextButton(key: const Key('chooseDownload'), onPressed: () => Navigator.pop(d, false), child: Text(s.download)),
                  FilledButton(key: const Key('chooseUpload'), onPressed: () => Navigator.pop(d, true), child: Text(s.upload)),
                ],
              ),
            ) ??
                false),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'VERIFY_EMAIL_SENT') {
        // Account made; it works once the emailed link is opened.
        setState(() {
          _sentTo = _email.text.trim();
          _signUp = false;
          _password.clear();
        });
      } else {
        setState(() => _error = s.authError(e.code));
      }
    } catch (e) {
      // Anything else (e.g. an unexpected reply) must not fail silently.
      debugPrint('sign-in failed: $e');
      if (mounted) setState(() => _error = s.authError('error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _checkEmail(BuildContext context, S s) => PaperCard(
        key: const Key('checkEmail'),
        padding: const EdgeInsets.all(22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('📬', textAlign: TextAlign.center, style: TextStyle(fontSize: 52)),
          Text(s.checkEmailTitle, textAlign: TextAlign.center, style: Fonts.display(24, color: context.ink)),
          const SizedBox(height: 10),
          Text(s.checkEmailBody(_sentTo!), textAlign: TextAlign.center, style: Fonts.body(15, color: context.ink.withValues(alpha: .8))),
          const SizedBox(height: 18),
          GameButton(
            key: const Key('backToSignIn'),
            expand: true,
            onTap: () => setState(() => _sentTo = null),
            child: Text(s.backToSignIn, style: Fonts.display(17, color: Colors.white)),
          ),
        ]),
      ).animate().fadeIn().scale(begin: const Offset(.95, .95));

  String get _serverUrl => _server.text.trim().isEmpty ? SyncController.defaultServer : _server.text.trim();

  Future<void> _forgot() => showDialog<void>(
        context: context,
        builder: (_) => ForgotPasswordDialog(server: _serverUrl, email: _email.text.trim(), client: context.read<AppState>().sync.client),
      );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    if (_sentTo != null) return _checkEmail(context, s);
    return PaperCard(
      padding: const EdgeInsets.all(20),
      child: AutofillGroup(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('☁️', textAlign: TextAlign.center, style: TextStyle(fontSize: 46)),
          Text(_signUp ? s.signUp : s.signIn, textAlign: TextAlign.center, style: Fonts.display(24, color: context.ink)),
          const SizedBox(height: 6),
          Text(s.accountHint, textAlign: TextAlign.center, style: Fonts.body(13.5, color: context.ink.withValues(alpha: .65))),
          if (widget.notice != null)
            Container(
              key: const Key('acctNotice'),
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Pal.jade.withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
              child: Text(widget.notice!, textAlign: TextAlign.center, style: Fonts.body(14, color: context.ink, w: FontWeight.w600)),
            ),
          const SizedBox(height: 16),
          if (_signUp) ...[
            TextField(key: const Key('acctName'), controller: _name, decoration: _field(context, s.accountName, Icons.person_rounded), autofillHints: const [AutofillHints.name]),
            const SizedBox(height: 10),
          ],
          TextField(
            key: const Key('acctEmail'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: _field(context, s.email, Icons.alternate_email_rounded),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('acctPassword'),
            controller: _password,
            obscureText: true,
            autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
            decoration: _field(context, s.password, Icons.lock_rounded),
            onSubmitted: (_) => _submit(),
          ),
          // The web app always talks to its own site; apps default to
          // tree.hvd.app, so the server field stays tucked away.
          if (_showServer) ...[
            const SizedBox(height: 10),
            TextField(
              key: const Key('acctServer'),
              controller: _server,
              keyboardType: TextInputType.url,
              decoration: _field(context, s.server, Icons.dns_rounded),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, key: const Key('acctError'), textAlign: TextAlign.center, style: Fonts.body(14, color: Pal.cinnabar, w: FontWeight.w600)),
            ).animate().shakeX(hz: 4, amount: 4),
          const SizedBox(height: 16),
          GameButton(
            key: const Key('acctSubmit'),
            expand: true,
            onTap: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                : Text(_signUp ? s.signUp : s.signIn, style: Fonts.display(17, color: Colors.white)),
          ),
          TextButton(
            key: const Key('acctToggle'),
            onPressed: () => setState(() {
              _signUp = !_signUp;
              _error = null;
            }),
            child: Text(_signUp ? s.haveAccount : s.noAccount),
          ),
          if (!_signUp && _canReset)
            TextButton(
              key: const Key('acctForgot'),
              onPressed: _forgot,
              child: Text(s.forgotPassword, style: Fonts.body(13.5)),
            ),
          if (!kIsWeb && !_showServer)
            TextButton.icon(
              key: const Key('acctShowServer'),
              onPressed: () => setState(() => _showServer = true),
              icon: const Icon(Icons.dns_rounded, size: 18),
              label: Text(s.server, style: Fonts.body(13)),
            ),
        ]),
      ),
    ).animate().fadeIn().slideY(begin: .1);
  }
}

/// Asks for an email and sends a password-reset link.
class ForgotPasswordDialog extends StatefulWidget {
  const ForgotPasswordDialog({super.key, required this.server, this.email = '', this.client});
  final String server;
  final String email;
  final http.Client? client;
  @override
  State<ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<ForgotPasswordDialog> {
  late final _email = TextEditingController(text: widget.email);
  bool _busy = false;
  String? _error, _sent;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = S.of(context);
    final email = _email.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api(widget.server, client: widget.client).requestPasswordReset(email);
      if (mounted) setState(() => _sent = email);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = s.authError(e.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.forgotPassword, style: Fonts.display(20)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: _sent != null
            ? Text(s.resetSent(_sent!), key: const Key('resetSent'), style: Fonts.body(15))
            : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(s.forgotBody, style: Fonts.body(14.5)),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('forgotEmail'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: _field(context, s.email, Icons.alternate_email_rounded),
                  onSubmitted: (_) => _send(),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_error!, key: const Key('forgotError'), style: Fonts.body(13.5, color: Pal.cinnabar)),
                  ),
              ]),
      ),
      actions: [
        TextButton(key: const Key('forgotClose'), onPressed: () => Navigator.pop(context), child: Text(s.close)),
        if (_sent == null)
          FilledButton(
            key: const Key('forgotSend'),
            onPressed: _busy ? null : _send,
            child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.sendLink),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- signed in

class _SignedIn extends StatelessWidget {
  const _SignedIn({required this.sync});
  final SyncController sync;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final a = sync.account!;
    final (icon, color) = switch (sync.status) {
      SyncStatus.idle => (Icons.cloud_done_rounded, Pal.jade),
      SyncStatus.syncing => (Icons.cloud_sync_rounded, Pal.sky),
      SyncStatus.offline => (Icons.cloud_off_rounded, Pal.tangerine),
      _ => (Icons.error_rounded, Pal.cinnabar),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PaperCard(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.signedInAs, style: Fonts.body(13, color: context.ink.withValues(alpha: .6))),
          Text(a.name, style: Fonts.display(22, color: context.ink)),
          Text(a.email, style: Fonts.body(14, color: context.ink.withValues(alpha: .7))),
          const Divider(height: 24),
          Text(s.familyOnServer, style: Fonts.body(13, color: context.ink.withValues(alpha: .6))),
          Text('${sync.familyName} · ${s.versionN(sync.version)} · ${s.roleName(sync.role)}',
              key: const Key('acctFamily'), style: Fonts.display(16, color: context.ink)),
          const SizedBox(height: 10),
          Row(children: [
            Icon(icon, color: color, key: Key('syncIcon-${sync.status.name}')),
            const SizedBox(width: 8),
            Expanded(child: Text(s.syncStatus(sync.status), style: Fonts.body(15, color: color, w: FontWeight.w600))),
            TextButton.icon(key: const Key('syncNow'), onPressed: sync.syncNow, icon: const Icon(Icons.sync_rounded), label: Text(s.syncNow)),
          ]),
          if (!sync.canEdit) Text(s.readOnly, style: Fonts.body(13, color: Pal.tangerineDeep)),
          if (sync.lastNotice == 'conflict')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(s.conflictNotice, key: const Key('conflictNotice'), style: Fonts.body(13, color: Pal.cinnabar)),
            ),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 8, children: [
            GameButton(
              key: const Key('openHistory'),
              color: Pal.violet,
              deep: Pal.violetDeep,
              onTap: () => pushGame(context, (_) => const HistoryScreen()),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.history_rounded, color: Colors.white),
                const SizedBox(width: 6),
                Text(s.history, style: Fonts.display(15, color: Colors.white)),
              ]),
            ),
            GameButton(
              key: const Key('signOut'),
              color: Pal.tangerine,
              deep: Pal.tangerineDeep,
              onTap: () {
                // Back to the first screen: the app shows the sign-in screen
                // there once nobody is signed in.
                Navigator.of(context).popUntil((r) => r.isFirst);
                sync.signOut();
              },
              child: Text(s.signOut, style: Fonts.display(15, color: Colors.white)),
            ),
          ]),
        ]),
      ).animate().fadeIn().slideY(begin: .1),
      // No family linked yet (e.g. the network dropped during first sign-in).
      if (sync.familyId != null) ...[
        const SizedBox(height: 14),
        _Members(sync: sync).animate().fadeIn(delay: 120.ms).slideY(begin: .1),
      ],
    ]);
  }
}

class _Members extends StatefulWidget {
  const _Members({required this.sync});
  final SyncController sync;
  @override
  State<_Members> createState() => _MembersState();
}

class _MembersState extends State<_Members> {
  List<Map<String, dynamic>>? _list;
  String? _error;
  String _role = 'editor';
  final _email = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final l = await widget.sync.api.members(widget.sync.familyId!);
      if (mounted) setState(() => _list = l);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = S.of(context).memberError(e.code));
    }
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _error = null);
    try {
      await f();
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = S.of(context).memberError(e.code));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final sync = widget.sync;
    final owner = sync.role == 'owner';
    return PaperCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('👨‍👩‍👧 ${s.members}', style: Fonts.display(17, color: context.ink)),
        const SizedBox(height: 6),
        if (_list == null && _error == null) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
        for (final m in _list ?? const <Map<String, dynamic>>[])
          ListTile(
            key: Key('member-${m['email']}'),
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: m['role'] == 'owner' ? Pal.gold : Pal.sky,
              child: Text((m['name'] as String).characters.firstOrNull ?? '?', style: const TextStyle(color: Colors.white)),
            ),
            title: Text(m['name'] as String, style: Fonts.body(15, color: context.ink, w: FontWeight.w600)),
            subtitle: Text('${m['email']} · ${s.roleName(m['role'] as String)}', style: Fonts.body(12.5, color: context.ink.withValues(alpha: .6))),
            trailing: m['role'] != 'owner' && (owner || m['userId'] == sync.account!.id)
                ? IconButton(
                    key: Key('removeMember-${m['email']}'),
                    icon: const Icon(Icons.person_remove_rounded, color: Pal.cinnabar),
                    onPressed: () => _run(() => sync.api.removeMember(sync.familyId!, m['userId'] as String)),
                  )
                : null,
          ),
        if (owner) ...[
          const Divider(height: 20),
          Text(s.addMember, style: Fonts.body(14, color: context.ink.withValues(alpha: .7), w: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            key: const Key('memberEmail'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: _field(context, s.memberEmailHint, Icons.alternate_email_rounded),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: PillToggle<String>(
                values: const ['editor', 'viewer'],
                labels: [s.roleName('editor'), s.roleName('viewer')],
                value: _role,
                onChanged: (r) => setState(() => _role = r),
              ),
            ),
            const SizedBox(width: 8),
            GameButton(
              key: const Key('addMember'),
              color: Pal.jade,
              deep: Pal.jadeDeep,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              onTap: () => _run(() async {
                await sync.api.addMember(sync.familyId!, _email.text.trim(), _role);
                _email.clear();
              }),
              child: const Icon(Icons.person_add_rounded, color: Colors.white),
            ),
          ]),
        ],
        if (_error != null)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, key: const Key('memberError'), style: Fonts.body(13.5, color: Pal.cinnabar))),
      ]),
    );
  }
}

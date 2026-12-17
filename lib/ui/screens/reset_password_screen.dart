import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../i18n.dart';
import '../../state/app_state.dart';
import '../../sync/api.dart';
import '../../sync/sync.dart';
import '../theme.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';

/// Opened from a password-reset email (tree.hvd.app/reset-password?token=…):
/// choose a new password, then go on to sign in.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.token, this.onDone});
  final String token;

  /// Called after "sign in" on the success card (shows the sign-in screen).
  final VoidCallback? onDone;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _p1 = TextEditingController(), _p2 = TextEditingController();
  bool _busy = false, _done = false;
  String? _error;

  @override
  void dispose() {
    _p1.dispose();
    _p2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = S.of(context);
    if (_p1.text != _p2.text) {
      setState(() => _error = s.passwordsDiffer);
      return;
    }
    final sync = context.read<AppState>().sync;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api(SyncController.defaultServer, client: sync.client).resetPassword(widget.token, _p1.text);
      // The server signed every device out; forget this one's session too.
      if (sync.signedIn) await sync.signOut();
      if (mounted) setState(() => _done = true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = s.authError(e.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _field(String label) => InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_rounded, color: Pal.cinnabar),
        filled: true,
        fillColor: (context.isDark ? Colors.white : Pal.peach).withValues(alpha: .12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      key: const Key('resetScreen'),
      body: SkyScene(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: PaperCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(_done ? '✅' : '🔑', textAlign: TextAlign.center, style: const TextStyle(fontSize: 50)),
                    Text(s.resetTitle, textAlign: TextAlign.center, style: Fonts.display(24, color: context.ink)),
                    const SizedBox(height: 14),
                    if (_done) ...[
                      Text(s.passwordChanged, key: const Key('passwordChanged'), textAlign: TextAlign.center, style: Fonts.body(15, color: context.ink)),
                      const SizedBox(height: 18),
                      GameButton(
                        key: const Key('resetGoSignIn'),
                        expand: true,
                        onTap: widget.onDone,
                        child: Text(s.signIn, style: Fonts.display(17, color: Colors.white)),
                      ),
                    ] else ...[
                      TextField(
                        key: const Key('resetPassword1'),
                        controller: _p1,
                        obscureText: true,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: _field(s.newPassword),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('resetPassword2'),
                        controller: _p2,
                        obscureText: true,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: _field(s.confirmPassword),
                        onSubmitted: (_) => _save(),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(_error!, key: const Key('resetError'), textAlign: TextAlign.center, style: Fonts.body(14, color: Pal.cinnabar, w: FontWeight.w600)),
                        ).animate().shakeX(hz: 4, amount: 4),
                      const SizedBox(height: 16),
                      GameButton(
                        key: const Key('resetSave'),
                        expand: true,
                        onTap: _busy ? null : _save,
                        child: _busy
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                            : Text(s.savePassword, style: Fonts.display(17, color: Colors.white)),
                      ),
                    ],
                  ]),
                ),
              ).animate().fadeIn().slideY(begin: .1),
            ),
          ),
        ),
      ),
    );
  }
}

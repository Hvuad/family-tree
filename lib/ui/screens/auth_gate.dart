import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../i18n.dart';
import '../../state/app_state.dart';
import 'home_screen.dart';
import 'invite.dart';
import 'reset_password_screen.dart';
import 'welcome_screen.dart';

/// What an emailed link asked for when it opened the web app.
enum LinkNotice { emailVerified, verifyLinkBad, resetLinkBad }

/// Home when signed in, otherwise the welcome (register / sign in) screen.
/// On the web it also handles the links from emails:
/// - /reset-password?token=…  → choose a new password
/// - /?verified=1[&invite=…]  → "email confirmed, sign in" (then join)
/// - ?error=…                 → the link was invalid or expired
/// - /join?invite=…           → join a family as one person (invite link)
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.requireSignIn = true, this.link});
  final bool requireSignIn;

  /// The address the web app was opened at (null in apps and tests).
  final Uri? link;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _resetToken;
  LinkNotice? _notice;

  @override
  void initState() {
    super.initState();
    final l = widget.link;
    if (l == null) return;
    final q = l.queryParameters;
    final reset = l.path.endsWith('/reset-password');
    // From the invite link itself, or carried along in the email-confirmation
    // link (which may open in another browser than the invite did).
    final invite = l.path.endsWith('/join') || q['verified'] == '1' ? q['invite'] : null;
    if (invite != null && invite.isNotEmpty) {
      final sync = context.read<AppState>().sync;
      sync.setPendingInvite(invite);
      // Already signed in: ask now. Otherwise sign-in uses it.
      if (sync.signedIn) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? askToJoin(context) : null);
    }
    if (reset && (q['token'] ?? '').isNotEmpty && q['error'] == null) {
      _resetToken = q['token'];
    } else if (q['error'] != null) {
      _notice = reset ? LinkNotice.resetLinkBad : LinkNotice.verifyLinkBad;
    } else if (q['verified'] == '1') {
      _notice = LinkNotice.emailVerified;
    }
    // Don't act on the same link again after a reload.
    if (kIsWeb && (reset || invite != null || q.isNotEmpty)) {
      SystemNavigator.routeInformationUpdated(uri: Uri(path: '/'), replace: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (_resetToken != null) {
      return ResetPasswordScreen(token: _resetToken!, onDone: () => setState(() => _resetToken = null));
    }
    if (!widget.requireSignIn || app.sync.signedIn) return const HomeScreen(key: Key('homeScreen'));
    final s = S.of(context);
    final notice = switch (_notice) {
      LinkNotice.emailVerified => s.emailVerifiedNotice,
      LinkNotice.verifyLinkBad => s.verifyLinkBad,
      LinkNotice.resetLinkBad => s.authError('INVALID_TOKEN'),
      null => null,
    };
    // Someone arriving from an email already has an account: start on sign in.
    return WelcomeScreen(notice: notice, startWithSignUp: _notice == null);
  }
}

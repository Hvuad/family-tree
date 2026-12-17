import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../i18n.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import 'account_screen.dart';
import 'invite.dart';

/// The first screen until someone signs in: register or sign in, then the
/// app opens on the home screen.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.notice, this.startWithSignUp = true});

  /// A line from an email link ("email confirmed", "link expired").
  final String? notice;
  final bool startWithSignUp;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = S.of(context);
    return Scaffold(
      key: const Key('welcomeScreen'),
      body: SkyScene(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                const Spacer(),
                PillToggle<UiLang>(
                  key: const Key('welcomeLang'),
                  values: UiLang.values,
                  labels: const ['ไทย', 'English'],
                  value: app.uiLang,
                  onChanged: app.setUiLang,
                ),
              ]),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Text('🌳', textAlign: TextAlign.center, style: TextStyle(fontSize: 64))
                          .animate()
                          .scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 1.seconds),
                      Text(
                        s.appTitle,
                        key: const Key('welcomeTitle'),
                        textAlign: TextAlign.center,
                        style: Fonts.display(40, color: Pal.cinnabar, w: FontWeight.w700).copyWith(
                          shadows: const [
                            Shadow(color: Colors.white, offset: Offset(0, 3)),
                            Shadow(color: Pal.gold, offset: Offset(0, 5)),
                          ],
                        ),
                      ).animate().fadeIn(delay: 150.ms).slideY(begin: -.3),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(color: Pal.ink.withValues(alpha: .78), borderRadius: BorderRadius.circular(18)),
                        child: Text(s.welcomeHint, textAlign: TextAlign.center, style: Fonts.body(13.5, color: Colors.white)),
                      ).animate().fadeIn(delay: 300.ms),
                      const SizedBox(height: 16),
                      if (context.watch<AppState>().sync.pendingInvite case final token?) ...[
                        InviteCard(token: token, footer: s.inviteSignIn),
                        const SizedBox(height: 12),
                      ],
                      SignInForm(startWithSignUp: startWithSignUp, notice: notice),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

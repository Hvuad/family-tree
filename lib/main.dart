import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:provider/provider.dart';

import 'audio/sfx.dart';
import 'i18n.dart';
import 'state/app_state.dart';
import 'ui/screens/auth_gate.dart';
import 'ui/theme.dart';
import 'ui/widgets/thai_delete.dart';

Future<void> main() async {
  // Web: plain paths (/reset-password), not #/ fragments, so email links
  // can be read and then cleared from the address bar.
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  await SfxPlayer.instance.init();
  // Web: the page address may be a link from an email (reset / confirm).
  runApp(FamilyTreeApp(state: state, link: kIsWeb ? Uri.base : null));
}

class FamilyTreeApp extends StatelessWidget {
  const FamilyTreeApp({super.key, required this.state, this.requireSignIn = true, this.link});
  final AppState state;

  /// The address the web app was opened at (see [AuthGate]).
  final Uri? link;

  /// Show the sign-in / register screen until someone is signed in.
  /// Off in widget tests that exercise the game without a server.
  final bool requireSignIn;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: state,
      child: Consumer<AppState>(builder: (context, app, _) {
        SfxPlayer.instance.enabled = app.sound;
        return MaterialApp(
          title: app.uiLang == UiLang.th ? 'ตระกูลของฉัน' : 'My Family Clan',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(false),
          darkTheme: buildTheme(true),
          themeMode: app.dark ? ThemeMode.dark : ThemeMode.light,
          locale: Locale(app.uiLang.name),
          supportedLocales: const [Locale('th'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Backspace deletes Thai text one character (e.g. one tone mark) at a time.
          builder: (context, child) => ThaiDeleteScope(child: child!),
          home: AuthGate(requireSignIn: requireSignIn, link: link),
        );
      }),
    );
  }
}

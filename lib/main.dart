import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'audio/sfx.dart';
import 'i18n.dart';
import 'state/app_state.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets/thai_delete.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  await SfxPlayer.instance.init();
  runApp(FamilyTreeApp(state: state));
}

class FamilyTreeApp extends StatelessWidget {
  const FamilyTreeApp({super.key, required this.state});
  final AppState state;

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
          home: const HomeScreen(),
        );
      }),
    );
  }
}

import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../audio/sfx.dart';
import '../../i18n.dart';
import '../../models/family.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/game_ui.dart';
import '../widgets/install_app.dart';
import '../widgets/sky_scene.dart';
import 'account_screen.dart';
import '../widgets/term_view.dart';
import 'person_sheet.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  bool get _desktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  Future<void> _export(BuildContext context) async {
    final s = S.of(context);
    final app = context.read<AppState>();
    final json = const JsonEncoder.withIndent('  ').convert(app.family.toJson());
    final messenger = ScaffoldMessenger.of(context);
    if (_desktop) {
      try {
        final loc = await getSaveLocation(suggestedName: 'family-tree.json', acceptedTypeGroups: const [XTypeGroup(label: 'JSON', extensions: ['json'])]);
        if (loc == null) return;
        await XFile.fromData(Uint8List.fromList(utf8.encode(json)), mimeType: 'application/json', name: 'family-tree.json').saveTo(loc.path);
        messenger.showSnackBar(SnackBar(content: Text(s.saved)));
        return;
      } catch (e) {
        debugPrint('save: $e');
      }
    }
    await Clipboard.setData(ClipboardData(text: json));
    messenger.showSnackBar(SnackBar(content: Text(s.copiedJson)));
  }

  Future<void> _import(BuildContext context) async {
    final s = S.of(context);
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    String? text;
    try {
      final f = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'JSON', extensions: ['json'])]);
      if (f != null) text = await f.readAsString();
    } catch (_) {
      if (!context.mounted) return;
      text = await _pasteDialog(context);
    }
    if (text == null) return;
    try {
      app.replaceFamily(Family.fromJson(jsonDecode(text) as Map<String, dynamic>));
      sfx(Sfx.correct);
      messenger.showSnackBar(SnackBar(content: Text(s.imported)));
    } catch (_) {
      sfx(Sfx.wrong);
      messenger.showSnackBar(SnackBar(content: Text(s.importFailed)));
    }
  }

  Future<String?> _pasteDialog(BuildContext context) {
    final s = S.of(context);
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: PaperCard(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(s.importJson, style: Fonts.display(20, color: ctx.ink)),
            const SizedBox(height: 10),
            TextField(controller: c, maxLines: 8, decoration: InputDecoration(hintText: s.pasteJson)),
            const SizedBox(height: 12),
            GameButton(onTap: () => Navigator.of(ctx).pop(c.text), child: Text(s.confirm)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = S.of(context);
    var i = 0;
    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: PaperCard(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Fonts.display(16, color: context.ink.withValues(alpha: .7))),
              const SizedBox(height: 10),
              child,
            ]),
          ).animate().fadeIn(delay: (i * 80).ms).slideY(begin: .2, delay: (i++ * 80).ms, curve: Curves.easeOutBack),
        );
    Widget sw(String key, IconData icon, String label, bool v, ValueChanged<bool> on) => SwitchListTile(
          key: Key(key),
          contentPadding: EdgeInsets.zero,
          secondary: Icon(icon, color: Pal.cinnabar),
          title: Text(label, style: Fonts.body(16, color: context.ink)),
          value: v,
          onChanged: (x) {
            sfx(Sfx.tap);
            on(x);
          },
        );

    return Scaffold(
      body: SkyScene(
        lanterns: false,
        child: SafeArea(
          child: Column(children: [
            GameTopBar(title: s.settings),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    section(
                      s.language,
                      PillToggle<UiLang>(
                        key: const Key('uiLangToggle'),
                        values: UiLang.values,
                        labels: const ['ไทย', 'English'],
                        value: app.uiLang,
                        onChanged: app.setUiLang,
                      ),
                    ),
                    section(
                      s.termLanguage,
                      PillToggle<TermLang>(
                        values: TermLang.values,
                        labels: [for (final l in TermLang.values) langName(s, l)],
                        value: app.termLang,
                        onChanged: app.setTermLang,
                      ),
                    ),
                    section(
                      '✨',
                      Column(children: [
                        sw('soundSwitch', Icons.volume_up_rounded, s.sound, app.sound, app.setSound),
                        sw('motionSwitch', Icons.motion_photos_off_rounded, s.reduceMotion, app.reduceMotion, app.setReduceMotion),
                        sw('darkSwitch', Icons.dark_mode_rounded, s.darkMode, app.dark, app.setDark),
                      ]),
                    ),
                    section(
                      '☁️ ${s.account}',
                      ListTile(
                        key: const Key('openAccount'),
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(app.sync.signedIn ? Icons.cloud_done_rounded : Icons.cloud_outlined, color: Pal.cinnabar),
                        title: Text(app.sync.signedIn ? app.sync.account!.email : s.signIn, style: Fonts.body(16, color: context.ink)),
                        subtitle: Text(s.syncStatus(app.sync.status), style: Fonts.body(13, color: context.ink.withValues(alpha: .6))),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => pushGame(context, (_) => const AccountScreen()),
                      ),
                    ),
                    if (InstallAppTile.shown) section('📲', const InstallAppTile()),
                    section(
                      '💾',
                      Wrap(spacing: 10, runSpacing: 6, children: [
                        GameButton(
                          key: const Key('exportBtn'),
                          color: Pal.jade,
                          deep: Pal.jadeDeep,
                          onTap: () => _export(context),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.upload_rounded), const SizedBox(width: 6), Text(s.exportJson, style: Fonts.display(15, color: Colors.white))]),
                        ),
                        GameButton(
                          key: const Key('importBtn'),
                          color: Pal.sky,
                          deep: Pal.skyDeep,
                          onTap: () => _import(context),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.download_rounded), const SizedBox(width: 6), Text(s.importJson, style: Fonts.display(15, color: Colors.white))]),
                        ),
                      ]),
                    ),
                    section(
                      '⚠️',
                      Wrap(spacing: 10, runSpacing: 6, children: [
                        GameButton(
                          key: const Key('resetProgress'),
                          color: Pal.tangerine,
                          deep: Pal.tangerineDeep,
                          onTap: () async {
                            if (await confirmDialog(context, s.areYouSure) == true) app.resetProgress();
                          },
                          child: Text(s.resetProgress, style: Fonts.display(15, color: Colors.white)),
                        ),
                        GameButton(
                          key: const Key('resetFamily'),
                          onTap: () async {
                            if (await confirmDialog(context, s.areYouSure) == true) app.resetFamily();
                          },
                          child: Text(s.resetFamily, style: Fonts.display(15, color: Colors.white)),
                        ),
                      ]),
                    ),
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

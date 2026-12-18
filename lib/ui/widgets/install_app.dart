import 'package:flutter/material.dart';

import '../../i18n.dart';
import '../../platform/pwa.dart';
import '../theme.dart';

/// "Install the app on this device", shown in a browser that isn't already
/// running the installed app. Chrome / Edge / Android get the browser's own
/// prompt; elsewhere (iPhone Safari, …) it explains how.
class InstallAppTile extends StatelessWidget {
  const InstallAppTile({super.key});

  static bool get shown => Pwa.supported && !Pwa.installed;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return ListTile(
      key: const Key('installApp'),
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.install_mobile_rounded, color: Pal.cinnabar),
      title: Text(s.installApp, style: Fonts.body(16, color: context.ink)),
      subtitle: Text(s.installAppBody, style: Fonts.body(13, color: context.ink.withValues(alpha: .6))),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () async {
        if (Pwa.canInstall) {
          await Pwa.install();
          return;
        }
        if (!context.mounted) return;
        await showDialog<void>(
          context: context,
          builder: (d) => AlertDialog(
            key: const Key('installHelp'),
            title: Text(s.installApp, style: Fonts.display(19)),
            content: Text(Pwa.isIos ? s.installIos : s.installOther, style: Fonts.body(15)),
            actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(MaterialLocalizations.of(context).okButtonLabel))],
          ),
        );
      },
    );
  }
}

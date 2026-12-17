import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../i18n.dart';
import '../../state/app_state.dart';
import '../../sync/api.dart';
import '../theme.dart';
import '../widgets/game_ui.dart';

/// "Ton invited you to the family tree X, as Mali", for the invite this
/// device opened. Shows the problem instead when the link is used or expired.
class InviteCard extends StatefulWidget {
  const InviteCard({super.key, required this.token, this.footer});
  final String token;
  final String? footer;

  @override
  State<InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends State<InviteCard> {
  Map<String, dynamic>? _info;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final j = await context.read<AppState>().sync.api.invite(widget.token);
      if (!mounted) return;
      setState(() {
        _info = j;
        if (j['status'] != 'ok') _error = 'invite_${j['status']}';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.code == 'not_found' ? 'invite_not_found' : e.code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final i = _info;
    final text = _error != null
        ? s.authError(_error!)
        : i == null
            ? '…'
            : s.invitedYou(i['invitedBy'] as String, i['familyName'] as String, i['personName'] as String);
    return Container(
      key: const Key('inviteCard'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: (_error != null ? Pal.cinnabar : Pal.jade).withValues(alpha: .14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: (_error != null ? Pal.cinnabar : Pal.jade).withValues(alpha: .5), width: 1.5),
      ),
      child: Row(children: [
        Text(_error != null ? '⚠️' : '💌', style: const TextStyle(fontSize: 30)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: Fonts.display(16, color: context.ink)),
            if (_error == null && widget.footer != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(widget.footer!, style: Fonts.body(13, color: context.ink.withValues(alpha: .7))),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Signed in and an invite link was opened: join that family now?
Future<void> askToJoin(BuildContext context) async {
  final sync = context.read<AppState>().sync;
  final token = sync.pendingInvite;
  if (token == null) return;
  final s = S.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final yes = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (d) => AlertDialog(
      content: SizedBox(width: 380, child: InviteCard(token: token)),
      actions: [
        TextButton(key: const Key('joinLater'), onPressed: () => Navigator.pop(d, false), child: Text(s.notNow)),
        FilledButton(key: const Key('joinNow'), onPressed: () => Navigator.pop(d, true), child: Text(s.join)),
      ],
    ),
  );
  if (yes != true) {
    await sync.setPendingInvite(null);
    return;
  }
  try {
    await sync.acceptPendingInvite();
    messenger.showSnackBar(SnackBar(key: const Key('joinedNotice'), content: Text(s.joined(sync.familyName))));
  } on ApiException catch (e) {
    messenger.showSnackBar(SnackBar(key: const Key('joinError'), content: Text(s.authError(e.code))));
  }
}

/// From a person's sheet: make a one-time link for them to join as that person.
class ShareInviteDialog extends StatefulWidget {
  const ShareInviteDialog({super.key, required this.personId, required this.name});
  final String personId, name;

  @override
  State<ShareInviteDialog> createState() => _ShareInviteDialogState();
}

class _ShareInviteDialogState extends State<ShareInviteDialog> {
  String _role = 'editor';
  String? _link, _error;
  bool _busy = false;

  Future<void> _make() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final link = await context.read<AppState>().sync.createInvite(widget.personId, _role);
      if (mounted) setState(() => _link = link);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = S.of(context).authError(e.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _link!));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.of(context).linkCopied)));
  }

  Future<void> _send(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      await SharePlus.instance.share(ShareParams(text: S.of(context).inviteMessage(widget.name, _link!), sharePositionOrigin: origin));
    } catch (e) {
      debugPrint('share failed: $e');
      await _copy(); // no share sheet here: the link is on the clipboard instead
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: PaperCard(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('💌', textAlign: TextAlign.center, style: TextStyle(fontSize: 40)),
            Text(s.inviteTitle(widget.name), textAlign: TextAlign.center, style: Fonts.display(21, color: context.ink)),
            const SizedBox(height: 8),
            Text(s.inviteBody(widget.name), style: Fonts.body(14, color: context.ink.withValues(alpha: .75))),
            const SizedBox(height: 14),
            if (_link == null) ...[
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: PillToggle<String>(
                    key: const Key('inviteRole'),
                    values: const ['editor', 'viewer'],
                    labels: [s.roleName('editor'), s.roleName('viewer')],
                    value: _role,
                    onChanged: (r) => setState(() => _role = r),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GameButton(
                key: const Key('inviteMake'),
                color: Pal.jade,
                deep: Pal.jadeDeep,
                expand: true,
                onTap: _busy ? null : _make,
                child: Text(_busy ? '…' : s.makeLink, style: Fonts.display(16, color: Colors.white)),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: context.ink.withValues(alpha: .06), borderRadius: BorderRadius.circular(14)),
                child: SelectableText(_link!, key: const Key('inviteLink'), style: Fonts.body(13.5, color: context.ink)),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: GameButton(
                    key: const Key('inviteCopy'),
                    color: Colors.white,
                    deep: const Color(0xFFE2C9A8),
                    expand: true,
                    onTap: _copy,
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.copy_rounded, size: 18, color: Pal.ink),
                      const SizedBox(width: 6),
                      Flexible(child: Text(s.copyLink, overflow: TextOverflow.ellipsis, style: Fonts.display(15, color: Pal.ink))),
                    ]),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (b) => GameButton(
                      key: const Key('inviteSend'),
                      color: Pal.jade,
                      deep: Pal.jadeDeep,
                      expand: true,
                      onTap: () => _send(b),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.share_rounded, size: 18, color: Colors.white),
                        const SizedBox(width: 6),
                        Flexible(child: Text(s.sendInvite, overflow: TextOverflow.ellipsis, style: Fonts.display(15, color: Colors.white))),
                      ]),
                    ),
                  ),
                ),
              ]),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!, key: const Key('inviteError'), style: Fonts.body(14, color: Pal.cinnabar)),
              ),
            const SizedBox(height: 6),
            TextButton(key: const Key('inviteClose'), onPressed: () => Navigator.pop(context), child: Text(s.close)),
          ]),
        ),
      ),
    );
  }
}

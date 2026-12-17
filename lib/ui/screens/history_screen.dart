import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../i18n.dart';
import '../../models/family.dart';
import '../../state/app_state.dart';
import '../../sync/api.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import 'person_sheet.dart' show confirmDialog;

/// Every saved version: who, when, what changed. Any version can be viewed
/// and restored (restoring adds a new version, so it can be undone too).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _items = <Revision>[];
  bool _loading = true, _more = true;
  String? _error;
  static const _page = 30;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool reset = false}) async {
    final sync = context.read<AppState>().sync;
    setState(() => _loading = true);
    try {
      final page = await sync.api.history(sync.familyId!, limit: _page, before: reset || _items.isEmpty ? null : _items.last.version);
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(page);
        _more = page.length == _page;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = S.of(context).authError(e.code));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _revert(Revision r) async {
    final s = S.of(context);
    final app = context.read<AppState>();
    if (await confirmDialog(context, s.revertConfirm(r.version)) != true) return;
    try {
      await app.sync.revertTo(r.version);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.reverted)));
      await _load(reset: true);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.conflict ? s.conflictNotice : s.authError(e.code))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final current = context.watch<AppState>().sync.version;
    return Scaffold(
      body: SkyScene(
        lanterns: false,
        child: SafeArea(
          child: Column(children: [
            GameTopBar(title: s.history),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: RefreshIndicator(
                    onRefresh: () => _load(reset: true),
                    child: ListView(padding: const EdgeInsets.all(16), children: [
                      if (_error != null) Text(_error!, style: Fonts.body(15, color: Pal.cinnabar)),
                      if (!_loading && _items.isEmpty && _error == null)
                        Padding(padding: const EdgeInsets.all(30), child: Text(s.noHistory, textAlign: TextAlign.center, style: Fonts.display(18, color: context.ink))),
                      for (final (i, r) in _items.indexed)
                        _RevisionCard(
                          r: r,
                          isCurrent: r.version == current,
                          onOpen: () => pushGame(context, (_) => _RevisionPreview(r: r, isCurrent: r.version == current, onRevert: () => _revert(r))),
                          onRevert: () => _revert(r),
                        ).animate().fadeIn(delay: (30 * (i % _page)).ms).slideX(begin: .05),
                      if (_loading) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
                      if (!_loading && _more && _items.isNotEmpty)
                        TextButton(key: const Key('historyMore'), onPressed: _load, child: Text(s.loadMore)),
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

String _when(DateTime t) =>
    '${t.day}/${t.month}/${t.year} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class _RevisionCard extends StatelessWidget {
  const _RevisionCard({required this.r, required this.isCurrent, required this.onOpen, required this.onRevert});
  final Revision r;
  final bool isCurrent;
  final VoidCallback onOpen, onRevert;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    Widget chip(String text, Color c) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: c.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
          child: Text(text, style: Fonts.body(12.5, color: c, w: FontWeight.w600)),
        );
    String names(List<Map<String, dynamic>> l) => l.take(4).map((p) => p['name']).join(', ') + (l.length > 4 ? ' …' : '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PaperCard(
        padding: const EdgeInsets.all(14),
        child: InkWell(
          key: Key('revision-${r.version}'),
          borderRadius: BorderRadius.circular(16),
          onTap: onOpen,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: r.isRevert ? Pal.violet : Pal.sky,
                child: Text('v${r.version}', style: Fonts.display(12, color: Colors.white)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.isRevert ? s.revertedTo(r.revertedFrom ?? 0) : s.byWho(r.byName),
                      style: Fonts.display(15.5, color: context.ink)),
                  Text('${r.isRevert ? '${s.byWho(r.byName)} · ' : ''}${_when(r.createdAt)} · ${s.peopleN(r.peopleCount)}',
                      style: Fonts.body(12, color: context.ink.withValues(alpha: .6))),
                ]),
              ),
              if (isCurrent)
                chip(s.current, Pal.jade)
              else
                IconButton(
                  key: Key('revert-${r.version}'),
                  tooltip: s.revertHere,
                  icon: const Icon(Icons.restore_rounded, color: Pal.violet),
                  onPressed: onRevert,
                ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (r.added.isNotEmpty) chip('+ ${s.added(r.added.length)}: ${names(r.added)}', Pal.jadeDeep),
              if (r.removed.isNotEmpty) chip('− ${s.removed(r.removed.length)}: ${names(r.removed)}', Pal.cinnabar),
              for (final c in r.changed.take(4))
                chip('✎ ${c['name']}: ${(c['fields'] as List).map((f) => s.fieldName(f as String)).join(', ')}', Pal.tangerineDeep),
              if (r.changed.length > 4) chip('✎ ${s.changed(r.changed.length)}', Pal.tangerineDeep),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Shows the people in an old version, with a restore button.
class _RevisionPreview extends StatefulWidget {
  const _RevisionPreview({required this.r, required this.isCurrent, required this.onRevert});
  final Revision r;
  final bool isCurrent;
  final Future<void> Function() onRevert;
  @override
  State<_RevisionPreview> createState() => _RevisionPreviewState();
}

class _RevisionPreviewState extends State<_RevisionPreview> {
  Family? _family;
  String? _error;

  @override
  void initState() {
    super.initState();
    final sync = context.read<AppState>().sync;
    sync.api.revision(sync.familyId!, widget.r.version).then((j) {
      if (mounted) setState(() => _family = Family.fromJson(j));
    }, onError: (Object e) {
      if (mounted) setState(() => _error = '$e');
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final f = _family;
    final people = f?.people.values.toList() ?? [];
    return Scaffold(
      body: SkyScene(
        lanterns: false,
        child: SafeArea(
          child: Column(children: [
            GameTopBar(title: '${s.history} · v${widget.r.version}'),
            if (_error != null) Text(_error!, style: Fonts.body(14, color: Pal.cinnabar)),
            Expanded(
              child: f == null
                  ? const Center(child: CircularProgressIndicator())
                  : GridView.extent(
                      padding: const EdgeInsets.all(16),
                      maxCrossAxisExtent: 130,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      children: [
                        for (final p in people)
                          PaperCard(
                            padding: const EdgeInsets.all(8),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              PersonAvatar(person: p, size: 56, interactive: false),
                              const SizedBox(height: 4),
                              Text(p.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Fonts.body(13, color: context.ink, w: FontWeight.w600)),
                              if (p.birthYear != null) Text('${p.birthYear}', style: Fonts.body(11, color: context.ink.withValues(alpha: .6))),
                            ]),
                          ),
                      ],
                    ),
            ),
            if (!widget.isCurrent)
              Padding(
                padding: const EdgeInsets.all(16),
                child: GameButton(
                  key: const Key('previewRevert'),
                  color: Pal.violet,
                  deep: Pal.violetDeep,
                  onTap: () async {
                    final nav = Navigator.of(context);
                    await widget.onRevert();
                    if (nav.canPop()) nav.pop();
                  },
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.restore_rounded, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(s.revertHere, style: Fonts.display(16, color: Colors.white)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

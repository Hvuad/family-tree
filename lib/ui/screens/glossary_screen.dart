import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../i18n.dart';
import '../../kinship/terms.dart';
import '../../models/custom_term.dart';
import '../../state/app_state.dart';
import '../../sync/api.dart';
import 'person_sheet.dart' show confirmDialog;
import '../theme.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import '../widgets/speak_button.dart';
import '../widgets/term_view.dart';

/// Searchable table of every kinship term.
List<KinTerm> filterTerms(String query) {
  final q = query.trim().toLowerCase();
  return kinTermList.where((t) {
    if (t.key == 'self') return false;
    if (q.isEmpty) return true;
    return [t.thai, t.hanzi, t.teochew, t.hainan, t.relation, kinTermEnglish[t.key] ?? '']
        .any((v) => v.toLowerCase().contains(q));
  }).toList();
}

class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key});

  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  String _q = '';

  /// Terms users added on the server (empty offline).
  List<CustomTerm> _custom = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<AppState>().sync.api.glossary();
      if (mounted) setState(() => _custom = list);
    } catch (e) {
      debugPrint('glossary load failed: $e');
    }
  }

  Future<void> _openEditor([CustomTerm? t]) async {
    final sync = context.read<AppState>().sync;
    if (!sync.signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.of(context).signInToAddTerm)));
      return;
    }
    final changed = await showDialog<bool>(context: context, builder: (_) => TermEditor(api: sync.api, term: t));
    if (changed == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final terms = filterTerms(_q);
    final q = _q.trim().toLowerCase();
    final custom = _custom.where((t) => q.isEmpty || t.matches(q)).toList();
    final myId = context.watch<AppState>().sync.account?.id;
    final cats = [KinCategory.close, KinCategory.paternal, KinCategory.maternal, KinCategory.inlaw];
    final catEn = {
      KinCategory.close: 'Close family',
      KinCategory.paternal: "Father's side",
      KinCategory.maternal: "Mother's side",
      KinCategory.inlaw: 'In-laws & nephews',
    };
    var n = 0;
    return Scaffold(
      body: SkyScene(
        lanterns: false,
        child: SafeArea(
          child: Column(children: [
            GameTopBar(title: s.glossary, trailing: [
              RoundGameButton(
                key: const Key('addTerm'),
                icon: Icons.add_rounded,
                tooltip: s.addTerm,
                size: 44,
                onTap: _openEditor,
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: TextField(
                  key: const Key('glossarySearch'),
                  decoration: InputDecoration(hintText: s.search, prefixIcon: const Icon(Icons.search_rounded)),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  for (final c in [...cats, null])
                    if (terms.any((t) => t.category == c) || custom.any((t) => t.kinCategory == c)) ...[
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                            child: Text(c == null ? s.termOther : (s.th ? c.label : catEn[c]!), style: Fonts.display(20, color: context.ink)),
                          ),
                        ),
                      ),
                      for (final t in terms.where((t) => t.category == c))
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 720),
                            child: _row(context, s, t).animate().fadeIn(delay: (min(n++, 15) * 30).ms).slideX(begin: .08),
                          ),
                        ),
                      for (final t in custom.where((t) => t.kinCategory == c))
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 720),
                            child: _row(context, s, t.asKinTerm, custom: t, mine: myId != null && t.createdBy == myId)
                                .animate()
                                .fadeIn(delay: (min(n++, 15) * 30).ms)
                                .slideX(begin: .08),
                          ),
                        ),
                    ],
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(s.approxHainan, textAlign: TextAlign.center, style: Fonts.body(12, color: context.ink.withValues(alpha: .6))),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, S s, KinTerm t, {CustomTerm? custom, bool mine = false}) {
    final color = custom != null && custom.kinCategory == null ? Pal.tangerine : switch (t.category) {
      KinCategory.paternal => Pal.sky,
      KinCategory.maternal => Pal.rose,
      KinCategory.inlaw => Pal.violet,
      _ => Pal.jade,
    };
    return Container(
      key: Key('term-${t.key}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(0, 0, 14, 0),
      decoration: BoxDecoration(
        color: context.isDark ? Pal.nightCard.withValues(alpha: .92) : Colors.white.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: IntrinsicHeight(
        child: Row(children: [
          Container(width: 8, decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.horizontal(left: Radius.circular(18)))),
          const SizedBox(width: 12),
          SizedBox(
            width: 64,
            child: Center(child: Text(t.hanzi.split(' / ').first, style: const TextStyle(fontSize: 24, color: Pal.cinnabar, fontWeight: FontWeight.w700))),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  [
                    if (s.th || custom == null) s.th ? t.relation : kinTermEnglish[t.key] ?? t.relation,
                    if (!s.th && custom != null) custom.english.isEmpty ? t.relation : custom.english,
                    if (custom != null) s.termAdded,
                  ].join(' · '),
                  style: Fonts.body(12.5, color: context.ink.withValues(alpha: .6)),
                ),
                const SizedBox(height: 2),
                Wrap(spacing: 14, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _pair(context, s.thai, t.thai, t.thai),
                  _pair(context, s.teochew, custom != null ? t.teochew : '${t.teochew} ${teochewMark(t)}'.trim(), t.teochew),
                  _pair(context, s.hainan, custom != null ? t.hainan : '${t.hainan} ${hainanMark(t)}'.trim(), t.hainan),
                ]),
                if (custom?.note case final note? when note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(note, style: Fonts.body(12.5, color: context.ink.withValues(alpha: .6))),
                  ),
              ]),
            ),
          ),
          if (mine)
            IconButton(
              key: Key('editTerm-${t.key}'),
              tooltip: s.editTerm,
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => _openEditor(custom),
            ),
        ]),
      ),
    );
  }

  Widget _pair(BuildContext context, String label, String v, String say) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: '$label ', style: Fonts.body(11.5, color: context.ink.withValues(alpha: .5))),
          TextSpan(text: v, style: Fonts.display(16, color: context.ink)),
        ])),
        if (say != noTerm) ...[const SizedBox(width: 4), SpeakButton(text: say, size: 24)],
      ]);
}

/// Adds a term, or edits / deletes [term] (one the user added). Pops true
/// when something changed on the server.
class TermEditor extends StatefulWidget {
  const TermEditor({super.key, required this.api, this.term});
  final Api api;
  final CustomTerm? term;

  @override
  State<TermEditor> createState() => _TermEditorState();
}

class _TermEditorState extends State<TermEditor> {
  late final CustomTerm? _old = widget.term;
  late final _relation = TextEditingController(text: _old?.relation ?? '');
  late final _thai = TextEditingController(text: _old?.thai ?? '');
  late final _hanzi = TextEditingController(text: _old?.hanzi ?? '');
  late final _teochew = TextEditingController(text: _old?.teochew ?? '');
  late final _hainan = TextEditingController(text: _old?.hainan ?? '');
  late final _english = TextEditingController(text: _old?.english ?? '');
  late final _note = TextEditingController(text: _old?.note ?? '');
  late String _category = _old?.category ?? 'other';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_relation, _thai, _hanzi, _teochew, _hainan, _english, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await fn();
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = S.of(context).authError(e.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _save() {
    final s = S.of(context);
    if (_relation.text.trim().isEmpty || _thai.text.trim().isEmpty) {
      setState(() => _error = s.termNeeds);
      return;
    }
    final t = CustomTerm(
      key: _old?.key ?? CustomTerm.newKey(),
      category: _category,
      relation: _relation.text,
      thai: _thai.text,
      hanzi: _hanzi.text,
      teochew: _teochew.text,
      hainan: _hainan.text,
      english: _english.text,
      note: _note.text,
    );
    _run(() => _old == null ? widget.api.addTerm(t) : widget.api.updateTerm(t));
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context, S.of(context).confirmDeleteTerm);
    if (ok == true && mounted) await _run(() => widget.api.deleteTerm(_old!.key));
  }

  String _catLabel(S s, String c) => switch (c) {
        'close' => s.th ? KinCategory.close.label : 'Close family',
        'paternal' => s.th ? KinCategory.paternal.label : "Father's side",
        'maternal' => s.th ? KinCategory.maternal.label : "Mother's side",
        'inlaw' => s.th ? KinCategory.inlaw.label : 'In-laws & nephews',
        _ => s.termOther,
      };

  Widget _field(String key, TextEditingController c, String label, {bool autofocus = false, int maxLength = 120}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          key: Key(key),
          controller: c,
          autofocus: autofocus,
          maxLength: maxLength,
          decoration: InputDecoration(labelText: label, counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: PaperCard(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(_old == null ? s.addTerm : s.editTerm, textAlign: TextAlign.center, style: Fonts.display(22, color: context.ink)),
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final c in CustomTerm.categories)
                  ChoiceChip(
                    key: Key('termCat-$c'),
                    label: Text(_catLabel(s, c)),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = c),
                  ),
              ]),
              const SizedBox(height: 12),
              _field('termRelation', _relation, s.termRelation, autofocus: _old == null, maxLength: 255),
              _field('termThai', _thai, s.thai),
              _field('termHanzi', _hanzi, s.termHanzi),
              _field('termTeochew', _teochew, s.teochew),
              _field('termHainan', _hainan, s.hainan),
              _field('termEnglish', _english, s.termEnglish, maxLength: 255),
              _field('termNote', _note, '${s.termNote} (${s.optional})', maxLength: 2000),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!, key: const Key('termError'), style: Fonts.body(14, color: Pal.cinnabar)),
                ),
              Row(children: [
                if (_old != null)
                  IconButton(
                    key: const Key('termDelete'),
                    tooltip: s.deleteTerm,
                    onPressed: _busy ? null : _delete,
                    icon: const Icon(Icons.delete_outline_rounded, color: Pal.cinnabar),
                  ),
                const Spacer(),
                TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(s.cancel)),
                const SizedBox(width: 8),
                GameButton(
                  key: const Key('termSave'),
                  color: Pal.jade,
                  deep: Pal.jadeDeep,
                  onTap: _busy ? null : _save,
                  child: Text(s.save),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

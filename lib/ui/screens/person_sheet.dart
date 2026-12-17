import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../audio/sfx.dart';
import '../../i18n.dart';
import '../../kinship/engine.dart';
import '../../models/family.dart';
import '../../models/person.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/birth_year_field.dart';
import '../widgets/celebrate.dart';
import '../widgets/game_ui.dart';
import '../widgets/term_view.dart';
import 'invite.dart';

/// Opens the animated person card for [id] in the shown family.
Future<void> showPersonSheet(BuildContext context, String id) {
  final still = context.reduceMotionNow;
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'close',
    barrierColor: Colors.black.withValues(alpha: .45),
    transitionDuration: Duration(milliseconds: still ? 150 : 480),
    pageBuilder: (_, _, _) => _PersonSheet(id: id),
    transitionBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: still
          ? child
          : ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: child),
    ),
  );
}

enum Rel { father, mother, spouse, son, daughter, brother, sister }

class _PersonSheet extends StatefulWidget {
  const _PersonSheet({required this.id});
  final String id;

  @override
  State<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<_PersonSheet> {
  late final TextEditingController _name;
  late final TextEditingController _full;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppState>().family[widget.id];
    _name = TextEditingController(text: p?.name ?? '');
    _full = TextEditingController(text: p?.fullName ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _full.dispose();
    super.dispose();
  }

  AppState get _app => context.read<AppState>();

  void _edit(void Function(Person p) fn) =>
      _app.editFamily((f) => fn(f[widget.id]!));

  Future<void> _share(Person p) async {
    if (!_app.sync.signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.of(context).needSignInToShare)));
      return;
    }
    await showDialog<void>(context: context, builder: (_) => ShareInviteDialog(personId: p.id, name: p.displayName));
  }

  Future<void> _pickPhoto(ImageSource src) async {
    try {
      final x = await ImagePicker().pickImage(source: src, maxWidth: 400, maxHeight: 400, imageQuality: 85);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      _edit((p) => p.photo = bytes);
      sfx(Sfx.pop);
    } catch (e) {
      debugPrint('photo: $e');
    }
  }

  Future<void> _addRelative(Rel rel) async {
    final s = S.of(context);
    final gender = switch (rel) {
      Rel.father || Rel.son || Rel.brother => Gender.male,
      Rel.mother || Rel.daughter || Rel.sister => Gender.female,
      Rel.spouse => null,
    };
    final fam = _app.family;
    final self = fam[widget.id]!;
    final isChild = rel == Rel.son || rel == Rel.daughter;
    final res = await askNewPerson(
      context,
      title: _relLabel(s, rel),
      gender: gender,
      otherParents: isChild && self.spouseIds.length > 1 ? fam.spouses(self) : const [],
    );
    if (res == null || !mounted) return;
    final (name: name, fullName: full, year: year, otherParentId: other) = res;
    final earned = _app.editFamily((f) {
      final p = f[widget.id]!;
      switch (rel) {
        case Rel.father:
          f.addFather(p, name, birthYear: year, fullName: full);
        case Rel.mother:
          f.addMother(p, name, birthYear: year, fullName: full);
        case Rel.spouse:
          f.addSpouse(p, name, birthYear: year, fullName: full);
        case Rel.son:
          f.addChild(p, name, Gender.male, birthYear: year, fullName: full, otherParentId: other);
        case Rel.daughter:
          f.addChild(p, name, Gender.female, birthYear: year, fullName: full, otherParentId: other);
        case Rel.brother:
          f.addSibling(p, name, Gender.male, birthYear: year, fullName: full);
        case Rel.sister:
          f.addSibling(p, name, Gender.female, birthYear: year, fullName: full);
      }
    }, added: true);
    if (!mounted) return;
    Navigator.of(context).pop();
    if (earned.isNotEmpty) celebrateBadges(context, earned);
  }

  String _relLabel(S s, Rel r) => switch (r) {
        Rel.father => s.father,
        Rel.mother => s.mother,
        Rel.spouse => s.spouse,
        Rel.son => s.son,
        Rel.daughter => s.daughter,
        Rel.brother => s.brother,
        Rel.sister => s.sister,
      };

  (IconData, Color, Color) _relStyle(Rel r) => switch (r) {
        Rel.father || Rel.mother => (Icons.elderly_rounded, Pal.sky, Pal.skyDeep),
        Rel.spouse => (Icons.favorite_rounded, Pal.rose, Pal.roseDeep),
        Rel.son || Rel.daughter => (Icons.child_care_rounded, Pal.jade, Pal.jadeDeep),
        Rel.brother || Rel.sister => (Icons.people_alt_rounded, Pal.tangerine, Pal.tangerineDeep),
      };

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = S.of(context);
    final fam = app.family;
    final p = fam[widget.id];
    if (p == null) return const SizedBox.shrink();
    final me = fam.me;
    final r = me == null ? null : KinshipEngine(fam).resolve(me, p);
    final (ring, _) = Pal.side(r?.side ?? Side.other);
    final isMobile = !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

    final rels = [
      if (p.fatherId == null) Rel.father,
      if (p.motherId == null) Rel.mother,
      Rel.spouse,
      Rel.son,
      Rel.daughter,
      Rel.brother,
      Rel.sister,
    ];

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Material(
            type: MaterialType.transparency,
            child: PaperCard(
              padding: EdgeInsets.zero,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    // Header band
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [ring.withValues(alpha: .9), Color.lerp(ring, Pal.gold, .45)!],
                        ),
                      ),
                      child: Column(children: [
                        Row(children: [
                          const Spacer(),
                          IconButton(
                            key: const Key('closeSheet'),
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded, color: Colors.white),
                          ),
                        ]),
                        PersonAvatar(person: p, size: 112, ring: Colors.white, mood: Mood.happy)
                            .animate()
                            .scale(begin: const Offset(.5, .5), curve: Curves.elasticOut, duration: 900.ms),
                        if (s.ageLine(birthYear: p.birthYear, age: p.ageIn(), alive: p.alive) case final line?)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Container(
                              key: const Key('sheetAge'),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                              decoration: BoxDecoration(color: Pal.ink.withValues(alpha: .25), borderRadius: BorderRadius.circular(20)),
                              child: Text('🎂 $line', style: Fonts.display(15, color: Colors.white)),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                          _chip(Icons.photo_library_rounded, s.pickPhoto, () => _pickPhoto(ImageSource.gallery)),
                          if (isMobile) _chip(Icons.photo_camera_rounded, s.takePhoto, () => _pickPhoto(ImageSource.camera)),
                          if (p.photo != null) _chip(Icons.delete_outline_rounded, s.removePhoto, () => _edit((p) => p.photo = null)),
                          // Owner: a link for this relative to join as themselves.
                          if (widget.id != fam.meId && app.sync.familyId != null && app.sync.role == 'owner')
                            KeyedSubtree(key: const Key('sharePerson'), child: _chip(Icons.share_rounded, s.shareLink, () => _share(p))),
                        ]),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        // I call them…
                        if (r != null && widget.id != fam.meId)
                          Container(
                            padding: const EdgeInsets.all(14),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: ring.withValues(alpha: .1),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: ring.withValues(alpha: .35), width: 1.5),
                            ),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${s.iCallThem} · ${s.th ? r.term.relation : r.relationEn}',
                                  style: Fonts.body(13, color: context.ink.withValues(alpha: .7))),
                              if (!s.th && !r.isFallback)
                                Text(r.english, style: Fonts.body(12, color: context.ink.withValues(alpha: .5))),
                              const SizedBox(height: 6),
                              TermTable(term: r.term),
                            ]),
                          ).animate().fadeIn(delay: 150.ms).slideY(begin: .2),
                        if (r == null && widget.id != fam.meId)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(s.notConnected, style: Fonts.body(14, color: context.ink.withValues(alpha: .6))),
                          ),
                        TextField(
                          key: const Key('personName'),
                          controller: _name,
                          style: Fonts.display(18, color: context.ink),
                          decoration: InputDecoration(labelText: s.nickname, prefixIcon: const Icon(Icons.face_rounded)),
                          onChanged: (v) => _edit((p) => p.name = v),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          key: const Key('personFullName'),
                          controller: _full,
                          style: Fonts.body(16, color: context.ink),
                          decoration: InputDecoration(labelText: '${s.fullName} (${s.optional})', prefixIcon: const Icon(Icons.badge_rounded)),
                          onChanged: (v) => _edit((p) => p.fullName = v),
                        ),
                        const SizedBox(height: 12),
                        Row(children: [
                          PillToggle<Gender>(
                            values: Gender.values,
                            labels: [s.male, s.female],
                            value: p.gender,
                            onChanged: (g) => _edit((p) => p.gender = g),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        BirthYearField(
                          fieldKey: const Key('personYear'),
                          modeKey: const Key('personYearMode'),
                          initial: p.birthYear,
                          onChanged: (y) => _edit((p) => p.birthYear = y),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(s.alive, style: Fonts.body(15, color: context.ink)),
                          value: p.alive,
                          onChanged: (v) => _edit((p) => p.alive = v),
                        ),
                        const SizedBox(height: 8),
                        Text(s.addRelative, style: Fonts.display(17, color: context.ink)),
                        const SizedBox(height: 10),
                        Wrap(spacing: 8, runSpacing: 4, children: [
                          for (final (i, rel) in rels.indexed)
                            GameButton(
                              key: Key('add-${rel.name}'),
                              color: _relStyle(rel).$2,
                              deep: _relStyle(rel).$3,
                              radius: 16,
                              depth: 4,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                              onTap: () => _addRelative(rel),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(_relStyle(rel).$1, size: 18),
                                const SizedBox(width: 6),
                                Text('+ ${_relLabel(s, rel)}', style: Fonts.display(14, color: Colors.white)),
                              ]),
                            ).animate().scale(delay: (200 + i * 50).ms, curve: Curves.elasticOut, duration: 700.ms),
                        ]),
                        const SizedBox(height: 14),
                        Row(children: [
                          if (widget.id != fam.meId)
                            Expanded(
                              child: GameButton(
                                key: const Key('setAsMe'),
                                color: Pal.gold,
                                deep: Pal.goldDeep,
                                radius: 16,
                                expand: true,
                                onTap: () {
                                  _app.editFamily((f) => f.meId = widget.id);
                                  sfx(Sfx.coin);
                                  Navigator.of(context).pop();
                                },
                                child: Text(s.setAsMe, style: Fonts.display(15, color: Colors.white)),
                              ),
                            ),
                          if (widget.id != fam.meId) const SizedBox(width: 10),
                          Expanded(
                            child: GameButton(
                              key: const Key('deletePerson'),
                              color: const Color(0xFF9A8C98),
                              deep: const Color(0xFF6B5E6A),
                              radius: 16,
                              expand: true,
                              onTap: () async {
                                final ok = await confirmDialog(context, s.confirmDelete);
                                if (ok != true || !context.mounted) return;
                                _app.editFamily((Family f) => f.remove(widget.id));
                                Navigator.of(context).pop();
                              },
                              child: Text(s.delete, style: Fonts.display(15, color: Colors.white)),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label, VoidCallback onTap) => ActionChip(
        avatar: Icon(icon, size: 18, color: Pal.ink),
        label: Text(label, style: Fonts.body(13, color: Pal.ink)),
        backgroundColor: Colors.white.withValues(alpha: .9),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        onPressed: onTap,
      );
}

/// Asks for a new relative's name and (optional) birth year.
typedef NewPerson = ({String name, String fullName, int? year, String? otherParentId});

/// Asks for a new relative's names and birth year. When [otherParents] has
/// several people (a parent with more than one spouse), also asks which of
/// them is the child's other parent.
Future<NewPerson?> askNewPerson(BuildContext context, {required String title, Gender? gender, List<Person> otherParents = const []}) {
  final s = S.of(context);
  final name = TextEditingController();
  final full = TextEditingController();
  int? year;
  String? other = otherParents.isEmpty ? null : otherParents.first.id;
  return showDialog<NewPerson>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
      void done() {
        final n = name.text.trim(), fn = full.text.trim();
        if (n.isEmpty && fn.isEmpty) return;
        Navigator.of(ctx).pop((name: n, fullName: fn, year: year, otherParentId: other));
      }

      return Dialog(
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: PaperCard(
            child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('+ $title', style: Fonts.display(22, color: ctx.ink)),
              const SizedBox(height: 14),
              TextField(
                key: const Key('newName'),
                controller: name,
                autofocus: true,
                decoration: InputDecoration(hintText: s.newPerson, prefixIcon: const Icon(Icons.face_rounded)),
                onSubmitted: (_) => done(),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('newFullName'),
                controller: full,
                decoration: InputDecoration(hintText: '${s.fullName} (${s.optional})', prefixIcon: const Icon(Icons.badge_rounded)),
                onSubmitted: (_) => done(),
              ),
              const SizedBox(height: 10),
              BirthYearField(
                fieldKey: const Key('newYear'),
                modeKey: const Key('newYearMode'),
                initial: null,
                optional: true,
                onChanged: (y) => year = y,
              ),
              if (otherParents.isNotEmpty) ...[
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerLeft, child: Text(s.otherParent, style: Fonts.body(14, color: ctx.ink.withValues(alpha: .7)))),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final op in otherParents)
                    ChoiceChip(
                      key: Key('otherParent-${op.id}'),
                      avatar: PersonAvatar(person: op, size: 28, interactive: false, ring: Pal.violet),
                      label: Text(op.displayName),
                      selected: other == op.id,
                      selectedColor: Pal.violet.withValues(alpha: .25),
                      onSelected: (_) {
                        sfx(Sfx.tap);
                        setLocal(() => other = op.id);
                      },
                    ),
                  ChoiceChip(
                    key: const Key('otherParent-none'),
                    label: Text(s.unknown),
                    selected: other == null,
                    onSelected: (_) => setLocal(() => other = null),
                  ),
                ]),
              ],
              const SizedBox(height: 18),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(s.cancel)),
                const SizedBox(width: 8),
                GameButton(
                  key: const Key('newSave'),
                  color: Pal.jade,
                  deep: Pal.jadeDeep,
                  onTap: done,
                  child: Text(s.save),
                ),
              ]),
            ])),
          ),
        ).animate().scale(begin: const Offset(.8, .8), curve: Curves.easeOutBack, duration: 350.ms),
      );
    }),
  );
}

Future<bool?> confirmDialog(BuildContext context, String message) {
  final s = S.of(context);
  return showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: PaperCard(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('🤔', style: TextStyle(fontSize: 44)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: Fonts.display(18, color: ctx.ink)),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              TextButton(key: const Key('confirmNo'), onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.cancel)),
              const SizedBox(width: 10),
              GameButton(
                key: const Key('confirmYes'),
                onTap: () => Navigator.of(ctx).pop(true),
                child: Text(s.confirm),
              ),
            ]),
          ]),
        ),
      ).animate().shake(hz: 3, duration: 400.ms),
    ),
  );
}

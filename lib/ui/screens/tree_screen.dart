import 'dart:math';
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../audio/sfx.dart';
import '../../i18n.dart';
import '../../kinship/engine.dart';
import '../../models/family.dart';
import '../../models/person.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../tree_layout.dart';
import '../widgets/avatar.dart';
import '../widgets/game_ui.dart';
import '../widgets/sky_scene.dart';
import '../widgets/term_view.dart';
import 'person_sheet.dart';

class TreeScreen extends StatefulWidget {
  const TreeScreen({super.key});

  @override
  State<TreeScreen> createState() => _TreeScreenState();
}

class _TreeScreenState extends State<TreeScreen> with TickerProviderStateMixin {
  final _tc = TransformationController();
  late final Ticker _ticker;
  final _clock = ValueNotifier<double>(0);
  final Map<String, Offset> _shown = {};
  final Map<String, double> _born = {};
  TreeLayout? _layout;
  bool _first = true;
  bool _still = false;
  Size _viewport = Size.zero;
  AnimationController? _camera;
  Family? _lastFamily;
  bool? _lastCompact;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration d) {
    _clock.value = d.inMicroseconds / 1e6;
    final l = _layout;
    if (l == null) return;
    for (final e in l.pos.entries) {
      final cur = _shown[e.key];
      _shown[e.key] = cur == null || _still ? e.value : Offset.lerp(cur, e.value, .14)!;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = context.reduceMotion;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    _camera?.dispose();
    _tc.dispose();
    super.dispose();
  }

  void _centerOn(String? id, {bool animate = true}) {
    final l = _layout;
    if (l == null || id == null || _viewport == Size.zero) return;
    final p = l.pos[id];
    if (p == null) return;
    final k = l.metrics.nodeW / TreeLayout.nodeW; // compact nodes need more zoom
    final scale = (min(_viewport.width / 820, _viewport.height / 760) / k).clamp(.5, 1.0 / k);
    _moveCamera(Offset(_viewport.width / 2 - p.dx * scale, _viewport.height * .48 - p.dy * scale), scale, animate);
  }

  /// Zooms out (or in) so every person is on screen.
  void _fitAll({bool animate = true}) {
    final l = _layout;
    if (l == null || l.pos.isEmpty || _viewport == Size.zero) return;
    final scale = min(_viewport.width / l.size.width, (_viewport.height - 60) / l.size.height).clamp(.05, 1.6);
    _moveCamera(
      Offset((_viewport.width - l.size.width * scale) / 2, (_viewport.height - l.size.height * scale) / 2),
      scale,
      animate,
    );
  }

  void _moveCamera(Offset translate, double scale, bool animate) {
    final target = Matrix4.identity()
      ..translateByDouble(translate.dx, translate.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
    if (!animate || _still) {
      _tc.value = target;
      return;
    }
    _camera?.dispose();
    final c = _camera = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    final tween = Matrix4Tween(begin: _tc.value.clone(), end: target);
    final curve = CurvedAnimation(parent: c, curve: Curves.easeInOutCubic);
    c.addListener(() => _tc.value = tween.evaluate(curve));
    c.forward();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = S.of(context);
    final fam = app.shownFamily;
    if (!identical(fam, _lastFamily)) {
      _lastFamily = fam;
      _shown.clear();
      _born.clear();
      _first = true;
    }

    return Scaffold(
      body: SkyScene(
        mountains: false,
        lanterns: !app.treeStyle.isCompact,
        style: app.treeStyle,
        child: SafeArea(
          child: Column(children: [
            GameTopBar(
                title: s.familyTree,
                onDark: switch (app.treeStyle) {
                  TreeStyle.lantern || TreeStyle.galaxy => true,
                  TreeStyle.ink => false,
                  TreeStyle.storybook || TreeStyle.compact => null,
                },
                trailing: [
              RoundGameButton(
                key: const Key('treeStyleButton'),
                icon: Icons.palette_rounded,
                tooltip: s.treeStyle,
                size: 44,
                onTap: () => showTreeStylePicker(context),
              ),
              const SizedBox(width: 8),
              PillToggle<bool>(
                values: const [false, true],
                labels: [s.myFamily, s.sampleFamily],
                value: app.showSample,
                onChanged: app.setShowSample,
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: PillToggle<TermLang>(
                values: TermLang.values,
                labels: [for (final l in TermLang.values) langName(s, l)],
                value: app.termLang,
                onChanged: app.setTermLang,
              ),
            ),
            Expanded(
              child: fam.isEmpty ? _Onboarding(onDone: () => setState(() {})) : _buildTree(context, app, fam),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildTree(BuildContext context, AppState app, Family fam) {
    final s = S.of(context);
    final compact = app.treeStyle.isCompact;
    final m = compact ? NodeMetrics.compact : NodeMetrics.normal;
    final layout = _layout = layoutFamily(fam, rootId: fam.meId, m: m);
    // Switching to or from compact moves the camera once the new layout is in.
    if (_lastCompact != compact) {
      final first = _lastCompact == null;
      _lastCompact = compact;
      if (!first) {
        WidgetsBinding.instance.addPostFrameCallback((_) => compact ? _fitAll() : _centerOn(fam.meId));
      }
    }
    final engine = KinshipEngine(fam);
    final me = fam.me;

    // New people grow out of a relative's position.
    var added = false;
    for (final id in layout.pos.keys) {
      if (_shown.containsKey(id)) continue;
      final p = fam[id]!;
      final from = [fam.father(p), fam.mother(p), ...fam.spouses(p), ...fam.children(p)]
          .whereType<Person>()
          .map((r) => _shown[r.id])
          .whereType<Offset>()
          .firstOrNull;
      _shown[id] = _first || from == null ? layout.pos[id]! : from;
    }
    _shown.removeWhere((k, _) => !layout.pos.containsKey(k));
    for (final e in layout.edges) {
      if (_born.containsKey(e.key)) continue;
      final g = (layout.generation[e.child] ?? 0) - (layout.generation.values.reduce(min));
      _born[e.key] = _first ? _clock.value + .3 + g * .35 : _clock.value;
      if (!_first) added = true;
    }
    if (added) sfx(Sfx.grow);
    if (_first) {
      _first = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => compact ? _fitAll(animate: false) : _centerOn(fam.meId, animate: false));
    }

    final nodes = <String, Widget>{
      for (final p in fam.people.values)
        p.id: _NodeCard(
          key: ValueKey(p.id),
          person: p,
          resolved: me == null ? null : engine.resolve(me, p),
          lang: app.termLang,
          style: app.treeStyle,
          isMe: p.id == fam.meId,
          onTap: () async {
            await showPersonSheet(context, p.id);
            if (mounted) setState(() {});
          },
        ),
    };

    return LayoutBuilder(builder: (context, c) {
      _viewport = c.biggest;
      return Stack(children: [
        InteractiveViewer(
          transformationController: _tc,
          constrained: false,
          minScale: .05,
          maxScale: 4,
          boundaryMargin: const EdgeInsets.all(1200),
          child: SizedBox(
            width: layout.size.width,
            height: layout.size.height,
            child: AnimatedBuilder(
              animation: _clock,
              builder: (context, _) => Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _BranchPainter(layout.edges, _shown, _born, _clock.value, _still, context.isDark, app.treeStyle, m),
                  ),
                ),
                for (final e in nodes.entries)
                  if (_shown[e.key] != null)
                    Positioned(
                      key: ValueKey('pos-${e.key}'),
                      left: _shown[e.key]!.dx - m.nodeW / 2,
                      top: _shown[e.key]!.dy - m.nodeH / 2,
                      width: m.nodeW,
                      height: m.nodeH,
                      child: e.value,
                    ),
              ]),
            ),
          ),
        ),
        Positioned(
          left: 16,
          bottom: 16,
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            _legend(s.paternal, Pal.sky),
            _legend(s.maternal, Pal.rose),
            _legend(s.inLaws, Pal.violet),
          ]).animate().fadeIn(delay: 600.ms).slideY(begin: .5),
        ),
        Positioned(
          right: 22,
          bottom: 84,
          child: RoundGameButton(
            key: const Key('fitAll'),
            icon: Icons.fit_screen_rounded,
            tooltip: s.fitAll,
            size: 44,
            onTap: _fitAll,
          ).animate().scale(delay: 600.ms, curve: Curves.elasticOut, duration: 800.ms),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: RoundGameButton(
            key: const Key('centerOnMe'),
            icon: Icons.my_location_rounded,
            tooltip: s.centerOnMe,
            color: Pal.gold,
            deep: Pal.goldDeep,
            iconColor: Colors.white,
            size: 56,
            onTap: () => _centerOn(fam.meId),
          ).animate().scale(delay: 500.ms, curve: Curves.elasticOut, duration: 800.ms),
        ),
        Positioned(
          top: 6,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: Pal.ink.withValues(alpha: .65), borderRadius: BorderRadius.circular(20)),
              child: Text(s.tapToEdit, style: Fonts.body(13, color: Colors.white)),
            ).animate().fadeIn(delay: 900.ms).then(delay: 4.seconds).fadeOut(duration: 800.ms),
          ),
        ),
      ]);
    });
  }

  Widget _legend(String label, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: (context.isDark ? Pal.nightCard : Colors.white).withValues(alpha: .9),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .08), blurRadius: 8)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: Fonts.body(12, color: context.ink)),
        ]),
      );
}

// ---------------------------------------------------------------- node card

class _NodeCard extends StatefulWidget {
  const _NodeCard({super.key, required this.person, required this.resolved, required this.lang, required this.style, required this.isMe, required this.onTap});
  final TreeStyle style;
  final Person person;
  final Resolved? resolved;
  final TermLang lang;
  final bool isMe;
  final VoidCallback onTap;

  @override
  State<_NodeCard> createState() => _NodeCardState();
}

class _NodeCardState extends State<_NodeCard> {
  bool _hover = false;

  /// Small card for the compact style: avatar, name and term, ~82×92.
  Widget _compact(BuildContext context, String term, String? ageLine, Color c, Color deep) {
    final p = widget.person;
    return Tooltip(
      message: [p.displayName, if (p.fullName.isNotEmpty && p.name.trim().isNotEmpty) p.fullName, ?ageLine].join('\n'),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: () {
            sfx(Sfx.pop);
            widget.onTap();
          },
          child: AnimatedScale(
            scale: _hover ? 1.15 : 1,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 2),
              Container(
                decoration: widget.isMe
                    ? BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Pal.gold.withValues(alpha: .9), blurRadius: 10, spreadRadius: 2)])
                    : null,
                child: PersonAvatar(person: p, size: NodeMetrics.compact.avatar, ring: widget.isMe ? Pal.gold : c, interactive: false),
              ),
              const SizedBox(height: 2),
              Text(p.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Fonts.body(10, color: context.ink, w: FontWeight.w500).copyWith(
                    height: 1.2,
                    shadows: [Shadow(color: (context.isDark ? Colors.black : Colors.white), blurRadius: 4)],
                  )),
              const SizedBox(height: 1),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                constraints: const BoxConstraints(maxWidth: 66),
                decoration: BoxDecoration(color: widget.isMe ? Pal.goldDeep : c, borderRadius: BorderRadius.circular(6)),
                child: Text(term,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: Fonts.display(9.5, color: Colors.white).copyWith(height: 1.15)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final r = widget.resolved;
    final (c, deep) = Pal.side(r?.side ?? Side.other);
    final term = r == null
        ? s.notConnected
        : widget.isMe
            ? s.me
            : r.isFallback
                ? (s.th ? r.term.thai : r.relationEn)
                : termOrThai(r.term, widget.lang);
    final (nameLook, termLook) = labelLooks(widget.style, c, deep, context.isDark);
    final ageLine = s.ageLine(birthYear: widget.person.birthYear, age: widget.person.ageIn(), alive: widget.person.alive);
    final card = widget.style.isCompact
        ? _compact(context, term, ageLine, c, deep)
        : MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () {
          sfx(Sfx.pop);
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _hover ? 1.08 : 1,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 18,
              child: widget.isMe
                  ? const Icon(Icons.workspace_premium_rounded, color: Pal.gold, size: 22, shadows: [Shadow(color: Pal.goldDeep, offset: Offset(0, 2))])
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: 0, end: -4, duration: 900.ms, curve: Curves.easeInOut)
                  : null,
            ),
            Tooltip(
              message: s.ageLine(birthYear: widget.person.birthYear, age: widget.person.ageIn(), alive: widget.person.alive) ?? '',
              child: PersonAvatar(person: widget.person, size: 84, ring: c, interactive: false, showAge: true),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              constraints: const BoxConstraints(maxWidth: 146),
              decoration: nameLook.deco,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(widget.person.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Fonts.body(13, color: nameLook.ink, w: FontWeight.w500)),
                if (widget.person.fullName.isNotEmpty && widget.person.name.trim().isNotEmpty)
                  Text(widget.person.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Fonts.body(10, color: nameLook.ink.withValues(alpha: .65))),
              ]),
            ),
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              constraints: const BoxConstraints(maxWidth: 148),
              decoration: termLook.deco,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(term, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: Fonts.display(15, color: termLook.ink)),
                if (widget.lang == TermLang.all && r != null && !r.isFallback && !widget.isMe)
                  Text('${r.term.thai} · ${r.term.hainan}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Fonts.body(10.5, color: termLook.ink.withValues(alpha: .9))),
              ]),
            ),
          ]),
        ),
      ),
    );
    return card
        .animate()
        .scaleXY(begin: 0, end: 1, duration: 700.ms, curve: Curves.elasticOut)
        .fadeIn(duration: 200.ms);
  }
}

// ---------------------------------------------------------------- branches

class _BranchPainter extends CustomPainter {
  _BranchPainter(this.edges, this.pos, this.born, this.t, this.still, this.dark, this.style, this.m);
  final NodeMetrics m;
  final TreeStyle style;
  final List<TreeEdge> edges;
  final Map<String, Offset> pos;
  final Map<String, double> born;
  final double t;
  final bool still, dark;

  // Offsets relative to the node centre (crown 18 + avatar 84).
  double get _avatarDy => m.avatarDy;
  double get _bottomDy => m.nodeH / 2 - (style.isCompact ? 3 : 8);
  double get _topDy => -m.nodeH / 2 + (style.isCompact ? 1 : 8);

  @override
  void paint(Canvas canvas, Size size) {
    // Spouse ropes first, so branches sit on top.
    for (final e in edges.where((e) => e.spouse)) {
      final a = pos[e.parents.first], b = pos[e.child];
      if (a == null || b == null) continue;
      final p = _progress(e);
      if (p <= 0) continue;
      final y = (a.dy + b.dy) / 2 + _avatarDy;
      final l = Offset(min(a.dx, b.dx) + m.avatar / 2 + 2, y), r = Offset(max(a.dx, b.dx) - m.avatar / 2 - 2, y);
      final mid = Offset.lerp(l, r, .5)!;
      final beat = still ? 1.0 : 1 + .12 * sin(t * 3.2);
      _spouseLink(canvas, Offset.lerp(mid, l, p)!, Offset.lerp(mid, r, p)!, mid, p, beat);
    }

    for (final e in edges.where((e) => !e.spouse)) {
      final ps = [for (final id in e.parents) pos[id]].whereType<Offset>().toList();
      final c = pos[e.child];
      if (ps.isEmpty || c == null) continue;
      final p = _progress(e);
      if (p <= 0) continue;
      final start = ps.length == 2
          ? Offset((ps[0].dx + ps[1].dx) / 2, (ps[0].dy + ps[1].dy) / 2 + _avatarDy)
          : ps[0] + Offset(0, _bottomDy);
      final end = c + Offset(0, _topDy);
      final midY = start.dy + (end.dy - start.dy) * .55;
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(start.dx, midY, end.dx, midY, end.dx, end.dy);
      final metric = path.computeMetrics().first;
      final part = metric.extractPath(0, metric.length * p);

      _branch(canvas, part, metric, p, e);
    }
  }

  // ---------------------------------------------------------------- styles

  void _spouseLink(Canvas canvas, Offset a, Offset b, Offset mid, double p, double beat) {
    switch (style) {
      case TreeStyle.storybook:
        canvas.drawLine(a, b, Paint()..color = Pal.gold..strokeWidth = 3.5..strokeCap = StrokeCap.round);
        _heart(canvas, mid, 11 * p * beat);
      case TreeStyle.compact:
        canvas.drawLine(a, b, Paint()..color = Pal.gold..strokeWidth = 2..strokeCap = StrokeCap.round);
        _heart(canvas, mid, 5 * p);
      case TreeStyle.lantern:
        _glowLine(canvas, Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy), Pal.gold, 2.5);
        _knot(canvas, mid, 12 * p * beat);
      case TreeStyle.ink:
        canvas.drawLine(a, b, Paint()..color = const Color(0xCC1E1E1E)..strokeWidth = 2.5..strokeCap = StrokeCap.round);
        _seal(canvas, mid, 13 * p);
      case TreeStyle.galaxy:
        _glowLine(canvas, Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy), const Color(0xFF9FD8FF), 1.6);
        _star(canvas, mid + const Offset(-7, 0), 6 * p * beat, const Color(0xFFFFE08A));
        _star(canvas, mid + const Offset(7, 0), 6 * p * (2 - beat), const Color(0xFFBFE6FF));
    }
  }

  void _branch(Canvas canvas, Path part, PathMetric metric, double p, TreeEdge e) {
    switch (style) {
      case TreeStyle.storybook:
        canvas.drawPath(
          part.shift(const Offset(0, 4)),
          Paint()
            ..color = Colors.black.withValues(alpha: dark ? .35 : .12)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 10
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        canvas.drawPath(part, _stroke(dark ? const Color(0xFF9C6B45) : const Color(0xFF8B5A2B), 8));
        canvas.drawPath(part.shift(const Offset(-1.5, -1)), _stroke(const Color(0xFFC9925E), 2.4));
      case TreeStyle.compact:
        canvas.drawPath(part, _stroke(dark ? const Color(0xFFC9925E) : const Color(0xFF8B5A2B), 2.2));
      case TreeStyle.lantern:
        _glowLine(canvas, part, Pal.gold, 3);
      case TreeStyle.ink:
        // A brush stroke: thick in the middle, thin at both ends.
        const n = 24;
        for (var k = 0; k < n; k++) {
          final a = metric.length * p * k / n, b = metric.length * p * (k + 1) / n;
          final f = (k + .5) / n;
          final width = 2.0 + 7.0 * sin(pi * f) * (0.85 + .15 * sin(f * 17 + e.child.hashCode));
          canvas.drawPath(metric.extractPath(a, b + .5), _stroke(const Color(0xE61A1A1A), width));
        }
      case TreeStyle.galaxy:
        _glowLine(canvas, part, const Color(0xFF7FD3FF), 1.8);
        // Sparks travelling from parent to child.
        if (!still && p >= 1) {
          for (var k = 0; k < 2; k++) {
            final f = ((t * .35 + k * .5 + (e.child.hashCode % 100) / 100) % 1.0);
            final tan = metric.getTangentForOffset(metric.length * f);
            if (tan != null) _star(canvas, tan.position, 3.2, Colors.white);
          }
        }
    }

    if (style.isCompact) return; // keep it clean

    // Decorations along the line.
    const spots = [.22, .45, .68, .86];
    for (var i = 0; i < spots.length; i++) {
      final f = spots[i];
      if (p < f) continue;
      final grow = ((p - f) * 5).clamp(0.0, 1.0);
      final tan = metric.getTangentForOffset(metric.length * f);
      if (tan == null) continue;
      final side = i.isEven ? 1.0 : -1.0;
      final sway = still ? 0.0 : sin(t * 1.8 + i + e.child.hashCode % 7) * .25;
      switch (style) {
        case TreeStyle.storybook:
          if (i == 1 && e.child.hashCode.isEven) {
            _blossom(canvas, tan.position, 7 * grow, t);
          } else {
            _leaf(canvas, tan.position, -tan.angle + side * pi / 2.6 + sway, 15 * grow);
          }
        case TreeStyle.lantern:
          if (i.isOdd) _miniLantern(canvas, tan.position, 7 * grow, sway);
        case TreeStyle.ink:
          if (i == 2) _plum(canvas, tan.position, 6 * grow);
          if (i == 0) canvas.drawCircle(tan.position + Offset(side * 6, 3), 2.2 * grow, Paint()..color = const Color(0xCC1A1A1A));
        case TreeStyle.compact:
          break;
        case TreeStyle.galaxy:
          _star(canvas, tan.position, 3.5 * grow * (still ? 1 : .8 + .2 * sin(t * 3 + i)), const Color(0xFFFFF4C9));
      }
    }
  }

  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;

  void _glowLine(Canvas canvas, Path path, Color c, double w) {
    canvas.drawPath(path, _stroke(c.withValues(alpha: .35), w * 4)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawPath(path, _stroke(c, w));
    canvas.drawPath(path, _stroke(Colors.white.withValues(alpha: .7), w * .35));
  }

  void _miniLantern(Canvas c, Offset at, double r, double sway) {
    if (r <= .5) return;
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(sway * .6);
    c.drawLine(Offset.zero, Offset(0, r * 1.2), Paint()..color = Pal.gold..strokeWidth = 1);
    final body = Rect.fromCenter(center: Offset(0, r * 2.2), width: r * 2, height: r * 1.7);
    c.drawCircle(body.center, r * 2.2, Paint()..shader = RadialGradient(colors: [const Color(0x66FFB347), Colors.transparent]).createShader(Rect.fromCircle(center: body.center, radius: r * 2.2)));
    c.drawOval(body, Paint()..color = Pal.cinnabar);
    c.drawRect(Rect.fromCenter(center: Offset(0, r * 1.35), width: r, height: r * .3), Paint()..color = Pal.gold);
    c.drawLine(Offset(0, r * 3.05), Offset(0, r * 3.7), Paint()..color = Pal.gold..strokeWidth = 1.5);
    c.restore();
  }

  void _knot(Canvas c, Offset at, double r) {
    if (r <= .5) return;
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(pi / 4);
    final sq = Rect.fromCenter(center: Offset.zero, width: r * 1.5, height: r * 1.5);
    c.drawRect(sq.inflate(r * .5), Paint()..color = Pal.gold.withValues(alpha: .25));
    c.drawRect(sq, Paint()..color = Pal.cinnabar);
    final line = Paint()
      ..color = const Color(0xFFFF8A80)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var k = 1; k < 3; k++) {
      final d = sq.width * k / 3 - sq.width / 2;
      c.drawLine(Offset(d, -sq.height / 2), Offset(d, sq.height / 2), line);
      c.drawLine(Offset(-sq.width / 2, d), Offset(sq.width / 2, d), line);
    }
    c.restore();
    // tassel
    c.drawLine(at + Offset(0, r * 1.1), at + Offset(0, r * 2.4), Paint()..color = Pal.cinnabar..strokeWidth = 2.5);
  }

  void _seal(Canvas c, Offset at, double r) {
    if (r <= .5) return;
    final box = RRect.fromRectAndRadius(Rect.fromCenter(center: at, width: r * 2, height: r * 2), Radius.circular(r * .2));
    c.drawRRect(box, Paint()..color = const Color(0xFFC1272D));
    final tp = TextPainter(
      text: TextSpan(text: '囍', style: TextStyle(color: const Color(0xFFF4ECDA), fontSize: r * 1.5, fontWeight: FontWeight.w700, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  void _plum(Canvas c, Offset at, double r) {
    if (r <= .5) return;
    final petal = Paint()..color = const Color(0xFFD7263D).withValues(alpha: .85);
    for (var k = 0; k < 5; k++) {
      final a = k * 2 * pi / 5;
      c.drawCircle(at + Offset(cos(a), sin(a)) * r * .7, r * .55, petal);
    }
    c.drawCircle(at, r * .3, Paint()..color = const Color(0xFF3A2A10));
  }

  void _star(Canvas c, Offset at, double r, Color color) {
    if (r <= .3) return;
    c.drawCircle(at, r * 2.6, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: .55), Colors.transparent]).createShader(Rect.fromCircle(center: at, radius: r * 2.6)));
    final path = Path();
    for (var k = 0; k < 8; k++) {
      final rr = k.isEven ? r : r * .35;
      final a = k * pi / 4 - pi / 2;
      final pt = at + Offset(cos(a), sin(a)) * rr;
      k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(path..close(), Paint()..color = color);
  }

  double _progress(TreeEdge e) {
    if (still) return 1;
    final b = born[e.key];
    if (b == null) return 1;
    return Curves.easeOutCubic.transform(((t - b) / .9).clamp(0.0, 1.0));
  }

  void _leaf(Canvas c, Offset at, double angle, double len) {
    if (len <= .5) return;
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(angle);
    final leaf = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(len * .5, -len * .45, len, 0)
      ..quadraticBezierTo(len * .5, len * .45, 0, 0);
    c.drawPath(
      leaf,
      Paint()
        ..shader = const LinearGradient(colors: [Pal.jadeDeep, Pal.jade, Color(0xFF7FD8A8)])
            .createShader(Rect.fromLTWH(0, -len / 2, len, len)),
    );
    c.drawLine(Offset.zero, Offset(len * .85, 0), Paint()..color = Pal.jadeDeep.withValues(alpha: .6)..strokeWidth = 1);
    c.restore();
  }

  void _blossom(Canvas c, Offset at, double r, double t) {
    if (r <= .5) return;
    final petal = Paint()..color = const Color(0xFFFF9EBB);
    for (var k = 0; k < 5; k++) {
      final a = k * 2 * pi / 5 + (still ? 0 : t * .3);
      c.drawCircle(at + Offset(cos(a), sin(a)) * r * .8, r * .6, petal);
    }
    c.drawCircle(at, r * .45, Paint()..color = Pal.gold);
  }

  void _heart(Canvas c, Offset at, double r) {
    if (r <= .5) return;
    final path = Path()
      ..moveTo(at.dx, at.dy + r * .9)
      ..cubicTo(at.dx - r * 1.6, at.dy - r * .2, at.dx - r * .7, at.dy - r * 1.4, at.dx, at.dy - r * .45)
      ..cubicTo(at.dx + r * .7, at.dy - r * 1.4, at.dx + r * 1.6, at.dy - r * .2, at.dx, at.dy + r * .9);
    c.drawCircle(at, r * 1.9, Paint()..color = Pal.rose.withValues(alpha: .18));
    c.drawPath(path, Paint()..color = Pal.cinnabar);
    c.drawCircle(at + Offset(-r * .45, -r * .55), r * .22, Paint()..color = Colors.white.withValues(alpha: .7));
  }

  @override
  bool shouldRepaint(_BranchPainter old) => true;
}

// ---------------------------------------------------------------- onboarding

class _Onboarding extends StatefulWidget {
  const _Onboarding({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<_Onboarding> {
  final _name = TextEditingController();
  final _full = TextEditingController();
  Gender _g = Gender.male;

  @override
  void dispose() {
    _name.dispose();
    _full.dispose();
    super.dispose();
  }

  void _go() {
    final n = _name.text.trim(), fn = _full.text.trim();
    if (n.isEmpty && fn.isEmpty) return;
    context.read<AppState>().editFamily((f) => f.add(n, _g, fullName: fn));
    sfx(Sfx.levelup);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: PaperCard(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('🌱', style: TextStyle(fontSize: 56))
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scaleXY(begin: .9, end: 1.1, duration: 1.2.seconds, curve: Curves.easeInOut),
              const SizedBox(height: 8),
              Text(s.welcomeTitle, textAlign: TextAlign.center, style: Fonts.display(26, color: context.ink)),
              const SizedBox(height: 6),
              Text(s.welcomeBody, style: Fonts.body(15, color: context.ink.withValues(alpha: .7))),
              const SizedBox(height: 20),
              TextField(
                key: const Key('onboardName'),
                controller: _name,
                textAlign: TextAlign.center,
                style: Fonts.display(20, color: context.ink),
                decoration: InputDecoration(hintText: s.yourName),
                onSubmitted: (_) => _go(),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('onboardFullName'),
                controller: _full,
                textAlign: TextAlign.center,
                style: Fonts.body(16, color: context.ink),
                decoration: InputDecoration(hintText: '${s.fullName} (${s.optional})'),
                onSubmitted: (_) => _go(),
              ),
              const SizedBox(height: 14),
              PillToggle<Gender>(
                values: Gender.values,
                labels: [s.male, s.female],
                value: _g,
                onChanged: (g) => setState(() => _g = g),
              ),
              const SizedBox(height: 22),
              GameButton(
                key: const Key('onboardStart'),
                color: Pal.jade,
                deep: Pal.jadeDeep,
                onTap: _go,
                sound: null,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.park_rounded),
                  const SizedBox(width: 8),
                  Text(s.start),
                ]),
              ),
            ]),
          ),
        ).animate().scale(begin: const Offset(.7, .7), curve: Curves.easeOutBack, duration: 600.ms).fadeIn(),
      ),
    );
  }
}

// ---------------------------------------------------------------- tree styles

typedef LabelLook = ({BoxDecoration deco, Color ink});

/// Decorations for the name label and the kinship-term pill in each style.
/// [c] / [deep] are the side colours (paternal, maternal, in-law).
(LabelLook, LabelLook) labelLooks(TreeStyle style, Color c, Color deep, bool dark) => switch (style) {
      TreeStyle.storybook || TreeStyle.compact => (
          (
            deco: BoxDecoration(
              color: dark ? Pal.nightCard : Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .1), blurRadius: 6, offset: const Offset(0, 2))],
            ),
            ink: dark ? Colors.white : Pal.ink,
          ),
          (
            deco: BoxDecoration(
              gradient: LinearGradient(colors: [Color.lerp(c, Colors.white, .15)!, c]),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: deep, offset: const Offset(0, 3))],
            ),
            ink: Colors.white,
          ),
        ),
      TreeStyle.lantern => (
          (
            deco: BoxDecoration(
              color: const Color(0xE62A0710),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Pal.gold.withValues(alpha: .7)),
            ),
            ink: const Color(0xFFFFE6A8),
          ),
          (
            deco: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE53935), Color(0xFFB71C1C)]),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Pal.gold, width: 2),
              boxShadow: [BoxShadow(color: const Color(0xFFFFB347).withValues(alpha: .6), blurRadius: 14)],
            ),
            ink: const Color(0xFFFFE6A8),
          ),
        ),
      TreeStyle.ink => (
          (
            deco: BoxDecoration(
              color: const Color(0xFFFBF6EA),
              border: Border.all(color: const Color(0xFF1E1E1E), width: 1.2),
            ),
            ink: const Color(0xFF1E1E1E),
          ),
          (
            deco: BoxDecoration(
              color: const Color(0xFFC1272D),
              borderRadius: BorderRadius.circular(3),
              border: Border(left: BorderSide(color: c, width: 5)),
            ),
            ink: const Color(0xFFFBF6EA),
          ),
        ),
      TreeStyle.galaxy => (
          (
            deco: BoxDecoration(
              color: const Color(0xB30B1030),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x667FD3FF)),
            ),
            ink: Colors.white,
          ),
          (
            deco: BoxDecoration(
              color: const Color(0xCC0B1030),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c, width: 1.5),
              boxShadow: [BoxShadow(color: c.withValues(alpha: .7), blurRadius: 12)],
            ),
            ink: Colors.white,
          ),
        ),
    };

/// Bottom sheet with a live preview of every tree style.
Future<void> showTreeStylePicker(BuildContext context) {
  final s = S.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheet) => Consumer<AppState>(
      builder: (sheet, app, _) => SafeArea(
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          decoration: BoxDecoration(
            color: sheet.isDark ? Pal.nightCard : Colors.white,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(s.treeStyle, style: Fonts.display(22, color: sheet.ink)),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth > 560 ? 4 : 2;
              final w = (c.maxWidth - 12 * (cols - 1)) / cols;
              return Wrap(spacing: 12, runSpacing: 12, children: [
                for (final (i, t) in TreeStyle.values.indexed)
                  SizedBox(
                    width: w,
                    child: _StyleTile(
                      style: t,
                      selected: app.treeStyle == t,
                      name: s.treeStyleName(t),
                      desc: s.treeStyleDesc(t),
                      onTap: () {
                        sfx(Sfx.pop);
                        app.setTreeStyle(t);
                      },
                    ).animate().fadeIn(delay: (60 * i).ms).slideY(begin: .2),
                  ),
              ]);
            }),
          ]),
        ),
      ),
    ),
  );
}

class _StyleTile extends StatelessWidget {
  const _StyleTile({required this.style, required this.selected, required this.name, required this.desc, required this.onTap});
  final TreeStyle style;
  final bool selected;
  final String name, desc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (nameLook, termLook) = labelLooks(style, Pal.sky, Pal.skyDeep, context.isDark);
    return GestureDetector(
      key: Key('treeStyle-${style.name}'),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? Pal.gold : Colors.transparent, width: 3),
          boxShadow: selected ? [BoxShadow(color: Pal.gold.withValues(alpha: .5), blurRadius: 12)] : const [],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 110,
              child: SkyScene(
                style: style,
                mountains: false,
                lanterns: false,
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: nameLook.deco,
                      child: Text(name, style: Fonts.body(11, color: nameLook.ink)),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: termLook.deco,
                      child: Text('อาแปะ', style: Fonts.display(13, color: termLook.ink)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(name, style: Fonts.display(15, color: context.ink))),
            if (selected) const Icon(Icons.check_circle_rounded, color: Pal.gold, size: 20),
          ]),
          Text(desc, style: Fonts.body(11.5, color: context.ink.withValues(alpha: .6))),
        ]),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../audio/sfx.dart';
import '../theme.dart';

/// Chunky 3D game button: it sinks when pressed and grows on hover.
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.child,
    required this.onTap,
    this.color = Pal.cinnabar,
    this.deep = Pal.cinnabarDeep,
    this.radius = 22,
    this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
    this.sound = Sfx.tap,
    this.depth = 6,
    this.expand = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color, deep;
  final double radius, depth;
  final EdgeInsets padding;
  final Sfx? sound;
  final bool expand;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _down = false, _hover = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final d = _down ? 1.0 : widget.depth;
    final color = enabled ? widget.color : Colors.grey.shade400;
    final deep = enabled ? widget.deep : Colors.grey.shade600;
    final face = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      margin: EdgeInsets.only(top: widget.depth - d),
      padding: widget.padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, .22)!, color],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: .35), width: 1.5),
        boxShadow: [
          BoxShadow(color: deep, offset: Offset(0, d)),
          BoxShadow(
            color: deep.withValues(alpha: .35),
            offset: Offset(0, d + 6),
            blurRadius: 14,
          ),
        ],
      ),
      child: DefaultTextStyle.merge(
        style: Fonts.display(18, color: Colors.white),
        child: IconTheme.merge(
          data: const IconThemeData(color: Colors.white),
          child: widget.expand ? Center(child: widget.child) : widget.child,
        ),
      ),
    );
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                if (widget.sound != null) sfx(widget.sound!);
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _hover && enabled ? 1.04 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: Padding(padding: EdgeInsets.only(bottom: widget.depth), child: face),
        ),
      ),
    );
  }
}

/// Round icon button in the same 3D style.
class RoundGameButton extends StatelessWidget {
  const RoundGameButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
    this.deep = const Color(0xFFE2C9A8),
    this.iconColor = Pal.ink,
    this.size = 48,
    this.tooltip,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final Color color, deep, iconColor;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final b = GameButton(
      onTap: onTap,
      color: color,
      deep: deep,
      radius: size,
      depth: 4,
      padding: EdgeInsets.all(size * .24),
      child: Icon(icon, size: size * .5, color: iconColor),
    );
    return tooltip == null ? b : Tooltip(message: tooltip!, child: b);
  }
}

/// Soft paper card with a warm shadow.
class PaperCard extends StatelessWidget {
  const PaperCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.color, this.radius = 28});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (dark ? Pal.nightCard.withValues(alpha: .92) : Colors.white.withValues(alpha: .94)),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: dark ? Colors.white12 : const Color(0xFFF3DFC4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: (dark ? Colors.black : const Color(0xFFB5652B)).withValues(alpha: dark ? .4 : .16),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// Segmented pill toggle with a sliding highlight.
class PillToggle<T> extends StatelessWidget {
  const PillToggle({super.key, required this.values, required this.labels, required this.value, required this.onChanged});
  final List<T> values;
  final List<String> labels;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: .08) : const Color(0xFFF7E6CF),
        borderRadius: BorderRadius.circular(40),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < values.length; i++)
          GestureDetector(
            onTap: () {
              sfx(Sfx.tap);
              onChanged(values[i]);
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: values[i] == value ? Pal.cinnabar : Colors.transparent,
                  borderRadius: BorderRadius.circular(40),
                  boxShadow: values[i] == value
                      ? [BoxShadow(color: Pal.cinnabar.withValues(alpha: .35), blurRadius: 10, offset: const Offset(0, 3))]
                      : null,
                ),
                child: Text(
                  labels[i],
                  style: Fonts.display(14,
                      w: FontWeight.w500,
                      color: values[i] == value ? Colors.white : (dark ? Colors.white70 : Pal.ink.withValues(alpha: .75))),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Coin counter that rolls up when the value changes.
class CoinCounter extends StatelessWidget {
  const CoinCounter({super.key, required this.value, this.icon = Icons.monetization_on_rounded, this.color = Pal.gold});
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
      decoration: BoxDecoration(
        color: Pal.ink.withValues(alpha: .78),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: .7), width: 1.5),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 24)
            .animate(onPlay: (c) => c.repeat(), key: ValueKey(value))
            .shimmer(duration: 1800.ms, color: Colors.white),
        const SizedBox(width: 6),
        TweenAnimationBuilder<double>(
          tween: Tween(end: value.toDouble()),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => Text('${v.round()}', style: Fonts.display(17, color: Colors.white)),
        ),
      ]),
    );
  }
}

/// A row of stars that pop in one by one.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 22, this.animate = false});
  final int stars;
  final double size;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 3; i++)
        Transform.translate(
          offset: Offset(0, i == 1 ? -size * .2 : 0),
          child: Icon(
            Icons.star_rounded,
            size: i == 1 ? size * 1.2 : size,
            color: i < stars ? Pal.gold : Colors.black.withValues(alpha: .15),
            shadows: i < stars ? [const Shadow(color: Pal.goldDeep, offset: Offset(0, 2))] : null,
          )
              .animate(target: animate ? 1 : 0)
              .scaleXY(begin: animate ? 0 : 1, end: 1, delay: (300 + i * 350).ms, duration: 500.ms, curve: Curves.elasticOut),
        ),
    ]);
  }
}

/// Game-scene page transition: zoom + fade (fade only with reduced motion).
/// Swiping back is turned off; the top bar's back button closes the screen.
class GameRoute<T> extends PageRouteBuilder<T> {
  GameRoute(WidgetBuilder builder, {bool still = false})
      : super(
          transitionDuration: Duration(milliseconds: still ? 200 : 520),
          reverseTransitionDuration: Duration(milliseconds: still ? 150 : 380),
          // No swipe / system-gesture back (Android back gesture, iOS
          // predictive back): screens close only with their ← button.
          pageBuilder: (c, _, _) => PopScope(canPop: false, child: builder(c)),
          transitionsBuilder: (c, a, s, child) {
            final curved = CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);
            if (still) return FadeTransition(opacity: a, child: child);
            return FadeTransition(
              opacity: CurvedAnimation(parent: a, curve: const Interval(0, .6)),
              child: ScaleTransition(
                scale: Tween(begin: .88, end: 1.0).animate(curved),
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, .06), end: Offset.zero).animate(curved),
                  child: child,
                ),
              ),
            );
          },
        );
}

Future<T?> pushGame<T>(BuildContext context, WidgetBuilder b) {
  sfx(Sfx.whoosh);
  return Navigator.of(context).push<T>(GameRoute<T>(b, still: context.reduceMotionNow));
}

/// Top bar used by inner screens: back button, title, trailing widgets.
class GameTopBar extends StatelessWidget {
  const GameTopBar({super.key, required this.title, this.trailing = const [], this.onDark});
  final String title;

  /// Force light title text over a dark background (null: follow the theme).
  final bool? onDark;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(children: [
        RoundGameButton(
          key: const Key('backButton'),
          icon: Icons.arrow_back_rounded,
          // pop, not maybePop: routes refuse gesture pops (PopScope above).
          onTap: () {
            final nav = Navigator.of(context);
            if (nav.canPop()) nav.pop();
          },
          size: 44,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Fonts.display(24, color: (onDark ?? context.isDark) ? Colors.white : context.ink).copyWith(
              shadows: [Shadow(color: ((onDark ?? context.isDark) ? Colors.black : Colors.white).withValues(alpha: .7), blurRadius: 8)],
            ),
          ).animate().fadeIn(duration: 300.ms).slideX(begin: -.15, curve: Curves.easeOutBack),
        ),
        ...trailing,
      ]),
    );
  }
}

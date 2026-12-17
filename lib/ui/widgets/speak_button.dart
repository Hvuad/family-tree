import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../audio/speech.dart';
import '../../i18n.dart';
import '../theme.dart';

/// A small speaker button that reads [text] aloud. Hidden for "—".
class SpeakButton extends StatelessWidget {
  const SpeakButton({super.key, required this.text, this.color, this.size = 30});
  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final say = Speaker.clean(text);
    if (say.isEmpty) return SizedBox(width: size, height: size);
    final c = color ?? Pal.cinnabar;
    return ValueListenableBuilder<String?>(
      valueListenable: Speaker.instance.speaking,
      builder: (context, now, _) {
        final on = now == say;
        Widget icon = Icon(on ? Icons.graphic_eq_rounded : Icons.volume_up_rounded, size: size * .58, color: on ? Colors.white : c);
        if (on && !context.reduceMotion) {
          icon = icon.animate(onPlay: (a) => a.repeat(reverse: true)).scaleXY(begin: .85, end: 1.15, duration: 380.ms);
        }
        return Tooltip(
          message: S.of(context).playSound,
          child: Material(
            color: on ? c : c.withValues(alpha: .12),
            shape: const CircleBorder(),
            child: InkWell(
              key: Key('speak-$say'),
              customBorder: const CircleBorder(),
              onTap: () => Speaker.instance.speak(text),
              child: SizedBox(width: size, height: size, child: Center(child: icon)),
            ),
          ),
        );
      },
    );
  }
}

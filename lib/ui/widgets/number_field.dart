import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../audio/sfx.dart';
import '../theme.dart';
import 'game_ui.dart';

/// A number input that opens an animated on-screen numpad when focused.
/// Physical keyboards still work (digits, Backspace, Enter, Escape).
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.maxLength = 4,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String? label, hint;
  final int maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (mounted) setState(() {});
      if (_focus.hasFocus) sfx(Sfx.pop);
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _set(String v) {
    widget.controller.value = TextEditingValue(text: v, selection: TextSelection.collapsed(offset: v.length));
    widget.onChanged?.call(v);
  }

  void _digit(String d) {
    final t = widget.controller.text;
    if (t.length >= widget.maxLength) {
      sfx(Sfx.wrong);
      return;
    }
    _set(t + d);
  }

  void _back() {
    final t = widget.controller.text;
    if (t.isNotEmpty) _set(t.substring(0, t.length - 1));
  }

  void _done() {
    _focus.unfocus();
    widget.onSubmitted?.call(widget.controller.text);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final ch = e.character;
    if (ch != null && RegExp(r'^[0-9]$').hasMatch(ch)) {
      _digit(ch);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _back();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter || e.logicalKey == LogicalKeyboardKey.escape) {
      _done();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final open = _focus.hasFocus;
    return TextFieldTapRegion(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Focus(
          onKeyEvent: _onKey,
          skipTraversal: true,
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            autofocus: widget.autofocus,
            readOnly: true, // no system keyboard: the numpad below replaces it
            showCursor: true,
            enableInteractiveSelection: false,
            style: Fonts.display(18, color: context.ink),
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
              prefixIcon: const Icon(Icons.cake_rounded),
              suffixIcon: AnimatedRotation(
                turns: open ? .5 : 0,
                duration: const Duration(milliseconds: 250),
                child: const Icon(Icons.dialpad_rounded),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: Duration(milliseconds: context.reduceMotion ? 0 : 320),
          curve: Curves.easeOutBack,
          alignment: Alignment.topCenter,
          child: open ? _Numpad(onDigit: _digit, onBack: _back, onDone: _done) : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }
}

class _Numpad extends StatelessWidget {
  const _Numpad({required this.onDigit, required this.onBack, required this.onDone});
  final ValueChanged<String> onDigit;
  final VoidCallback onBack, onDone;

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'back', '0', 'done'];
    return Container(
      key: const Key('numpad'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
      decoration: BoxDecoration(
        color: context.isDark ? Colors.white.withValues(alpha: .06) : const Color(0xFFFFF1DC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.isDark ? Colors.white12 : const Color(0xFFF3DFC4), width: 1.5),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: LayoutBuilder(builder: (context, c) {
            final w = (c.maxWidth - 2 * 8) / 3;
            return Wrap(spacing: 8, runSpacing: 2, children: [
              for (final (i, k) in keys.indexed)
                SizedBox(
                  width: w,
                  child: GameButton(
                    key: Key('numpad-$k'),
                    color: switch (k) { 'done' => Pal.jade, 'back' => Pal.tangerine, _ => Colors.white },
                    deep: switch (k) { 'done' => Pal.jadeDeep, 'back' => Pal.tangerineDeep, _ => const Color(0xFFE2C9A8) },
                    radius: 14,
                    depth: 4,
                    expand: true,
                    sound: Sfx.tap,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    onTap: () => switch (k) { 'done' => onDone(), 'back' => onBack(), _ => onDigit(k) },
                    child: switch (k) {
                      'done' => const Icon(Icons.check_rounded, size: 24),
                      'back' => const Icon(Icons.backspace_rounded, size: 22),
                      _ => Text(k, style: Fonts.display(22, color: Pal.ink)),
                    },
                  ),
                ).animate().scale(delay: (i * 18).ms, duration: 300.ms, curve: Curves.easeOutBack, begin: const Offset(.6, .6)).fadeIn(duration: 150.ms),
            ]);
          }),
        ),
      ),
    );
  }
}

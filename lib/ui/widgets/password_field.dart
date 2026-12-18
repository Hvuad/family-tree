import 'package:flutter/material.dart';

import '../../i18n.dart';

/// A password box with an eye button that shows or hides what was typed.
/// The eye's key is the field's key value plus `Eye` (e.g. `acctPasswordEye`).
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.decoration,
    this.autofillHints,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final InputDecoration decoration;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final k = widget.key;
    return TextField(
      controller: widget.controller,
      obscureText: _hidden,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: widget.autofillHints,
      onSubmitted: widget.onSubmitted,
      decoration: widget.decoration.copyWith(
        suffixIcon: IconButton(
          key: k is ValueKey<String> ? Key('${k.value}Eye') : null,
          tooltip: _hidden ? s.showPassword : s.hidePassword,
          icon: Icon(_hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
    );
  }
}

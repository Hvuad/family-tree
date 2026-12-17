import 'package:flutter/material.dart';

import '../../i18n.dart';
import '../../models/person.dart';
import '../theme.dart';
import 'game_ui.dart';
import 'number_field.dart';

/// Birth year input that also takes an age ("how old now"). Either way it
/// reports a birth year (or null) through [onChanged], and shows what it
/// understood ("Born in 1994") under the field.
class BirthYearField extends StatefulWidget {
  const BirthYearField({
    super.key,
    required this.initial,
    required this.onChanged,
    required this.fieldKey,
    required this.modeKey,
    this.optional = false,
  });

  final int? initial;
  final ValueChanged<int?> onChanged;

  /// Keys for the number field and the year/age switch (tests).
  final Key fieldKey, modeKey;
  final bool optional;

  @override
  State<BirthYearField> createState() => _BirthYearFieldState();
}

class _BirthYearFieldState extends State<BirthYearField> {
  late final TextEditingController _text = TextEditingController(text: widget.initial?.toString() ?? '');
  bool _asAge = false;
  late int? _year = widget.initial;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _typed(String v) {
    setState(() => _year = Person.birthYearFrom(v, asAge: _asAge));
    widget.onChanged(_year);
  }

  /// Switching keeps the value: 1994 becomes "31" in age mode, and back.
  void _switch(bool asAge) {
    if (asAge == _asAge) return;
    final y = _year;
    setState(() {
      _asAge = asAge;
      _text.text = y == null ? '' : (asAge ? DateTime.now().year - y : y).toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final y = _year;
    final typed = _text.text.isNotEmpty;
    final label = _asAge ? s.ageNow : s.birthYear;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Align(
        alignment: Alignment.centerLeft,
        child: PillToggle<bool>(
          key: widget.modeKey,
          values: const [false, true],
          labels: [s.byYear, s.byAge],
          value: _asAge,
          onChanged: _switch,
        ),
      ),
      const SizedBox(height: 8),
      NumberField(
        key: widget.fieldKey,
        controller: _text,
        maxLength: _asAge ? 3 : 4,
        label: widget.optional ? null : label,
        hint: widget.optional ? '$label (${s.optional})' : null,
        onChanged: _typed,
      ),
      // What was understood, once there is something to understand.
      if (typed && y != null && (_asAge || y.toString() != _text.text))
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 12),
          child: Text(s.bornIn(y), key: const Key('bornIn'), style: Fonts.body(13, color: context.ink.withValues(alpha: .65))),
        ),
    ]);
  }
}

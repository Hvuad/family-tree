import 'package:flutter/widgets.dart';

/// Thai letters, vowels, tone marks and digits.
bool isThai(int codeUnit) => codeUnit >= 0x0E00 && codeUnit <= 0x0E7F;

/// Deletes one Unicode code point next to the caret instead of a whole
/// grapheme cluster, so in "ก้" Backspace removes only the tone mark "้".
/// Returns null when this rule does not apply (a selection, the start or end
/// of the text, or a character that is not Thai): use the normal delete.
TextEditingValue? deleteThaiChar(TextEditingValue v, {required bool forward}) {
  final sel = v.selection;
  if (!sel.isValid || !sel.isCollapsed) return null;
  final text = v.text;
  final at = sel.baseOffset;
  if (forward) {
    if (at >= text.length || !isThai(text.codeUnitAt(at))) return null;
    return TextEditingValue(
      text: text.replaceRange(at, at + 1, ''),
      selection: TextSelection.collapsed(offset: at),
    );
  }
  if (at <= 0 || !isThai(text.codeUnitAt(at - 1))) return null;
  return TextEditingValue(
    text: text.replaceRange(at - 1, at, ''),
    selection: TextSelection.collapsed(offset: at - 1),
  );
}

/// Overrides the text field's character delete (Backspace / Delete on a
/// hardware keyboard) so Thai text is deleted one character at a time.
/// Everything else falls through to Flutter's normal behaviour.
class ThaiDeleteAction extends ContextAction<DeleteCharacterIntent> {
  EditableTextState? _field() =>
      primaryFocus?.context?.findAncestorStateOfType<EditableTextState>();

  @override
  bool isEnabled(DeleteCharacterIntent intent, [BuildContext? context]) =>
      callingAction?.isEnabled(intent) ?? _field() != null;

  @override
  Object? invoke(DeleteCharacterIntent intent, [BuildContext? context]) {
    final field = _field();
    if (field != null && !field.widget.readOnly) {
      final next = deleteThaiChar(field.textEditingValue, forward: intent.forward);
      if (next != null) {
        field.userUpdateTextEditingValue(next, SelectionChangedCause.keyboard);
        return null;
      }
    }
    return callingAction?.invoke(intent);
  }
}

/// Wrap the app with this so every text field gets [ThaiDeleteAction].
class ThaiDeleteScope extends StatelessWidget {
  const ThaiDeleteScope({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
        actions: <Type, Action<Intent>>{DeleteCharacterIntent: ThaiDeleteAction()},
        child: child,
      );
}

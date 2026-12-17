import 'package:flutter/material.dart';

import '../../i18n.dart';
import '../../kinship/terms.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import 'speak_button.dart';

/// "?" when a Teochew reading has no source.
String teochewMark(KinTerm t) => t.teochew == noTerm || t.teochewSourced ? '' : '?';

/// "~" for a sourced (approximate) Hainanese reading, "?" for unconfirmed.
String hainanMark(KinTerm t) => t.hainan == noTerm ? '' : (t.hainanSourced ? '~' : '?');

/// The term in [l], falling back to Thai when there is no known term.
String termOrThai(KinTerm t, TermLang l) {
  final v = termIn(t, l);
  return v == noTerm ? t.thai : v;
}

String termIn(KinTerm t, TermLang l) => switch (l) {
      TermLang.thai => t.thai,
      TermLang.teochew => t.teochew,
      TermLang.hainan => t.hainan,
      TermLang.all => t.teochew,
    };

String langName(S s, TermLang l) => switch (l) {
      TermLang.thai => s.thai,
      TermLang.teochew => s.teochew,
      TermLang.hainan => s.hainan,
      TermLang.all => s.all,
    };

/// The three readings of a term, as rows: Thai / Teochew / Hainanese.
class TermTable extends StatelessWidget {
  const TermTable({super.key, required this.term, this.compact = false, this.color});
  final KinTerm term;
  final bool compact;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = color ?? context.ink;
    Widget row(String label, String value, {String? hz, String mark = ''}) => Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 2 : 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(
              width: compact ? 64 : 80,
              child: Text(label, style: Fonts.body(compact ? 12 : 13, color: c.withValues(alpha: .6))),
            ),
            SpeakButton(text: value, size: compact ? 24 : 30, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: value, style: Fonts.display(compact ? 15 : 19, color: c)),
                if (hz != null && hz != '—')
                  TextSpan(text: '  $hz', style: TextStyle(fontSize: compact ? 14 : 18, color: Pal.cinnabar, fontWeight: FontWeight.w600)),
                if (mark.isNotEmpty && value != noTerm) TextSpan(text: ' $mark', style: Fonts.body(13, color: c.withValues(alpha: .5))),
              ])),
            ),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      row(s.thai, term.thai),
      row(s.teochew, term.teochew, hz: term.hanzi, mark: teochewMark(term)),
      row(s.hainan, term.hainan, mark: hainanMark(term)),
    ]);
  }
}

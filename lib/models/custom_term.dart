import 'dart:math';

import '../kinship/terms.dart';

/// A kinship term added by a user (stored on the server, shared by everyone).
class CustomTerm {
  CustomTerm({
    required this.key,
    this.category = 'other',
    required this.relation,
    this.english = '',
    required this.thai,
    this.hanzi = '',
    this.teochew = '',
    this.hainan = '',
    this.note,
    this.createdBy,
  });

  final String key;

  /// close, paternal, maternal, inlaw or other.
  String category;
  String relation, english, thai, hanzi, teochew, hainan;
  String? note;
  final String? createdBy;

  static const categories = ['close', 'paternal', 'maternal', 'inlaw', 'other'];

  /// A new server key ("u.k3j9x0q2ab").
  static String newKey() {
    final r = Random.secure();
    const abc = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return 'u.${List.generate(10, (_) => abc[r.nextInt(abc.length)]).join()}';
  }

  /// The glossary section; null for "other".
  KinCategory? get kinCategory => switch (category) {
        'close' => KinCategory.close,
        'paternal' => KinCategory.paternal,
        'maternal' => KinCategory.maternal,
        'inlaw' => KinCategory.inlaw,
        _ => null,
      };

  /// As a [KinTerm] for display; empty readings show as "—".
  KinTerm get asKinTerm {
    String or(String v) => v.trim().isEmpty ? noTerm : v.trim();
    return KinTerm(
      key: key,
      category: kinCategory ?? KinCategory.self,
      relation: relation,
      thai: thai,
      hanzi: or(hanzi),
      teochew: or(teochew),
      hainan: or(hainan),
    );
  }

  bool matches(String q) => [thai, hanzi, teochew, hainan, relation, english, note ?? ''].any((v) => v.toLowerCase().contains(q));

  factory CustomTerm.fromJson(Map<String, dynamic> j) => CustomTerm(
        key: j['key'] as String,
        category: j['category'] as String? ?? 'other',
        relation: j['relation'] as String? ?? '',
        english: j['english'] as String? ?? '',
        thai: j['thai'] as String? ?? '',
        hanzi: j['hanzi'] as String? ?? '',
        teochew: j['teochew'] as String? ?? '',
        hainan: j['hainan'] as String? ?? '',
        note: j['note'] as String?,
        createdBy: j['createdBy'] as String?,
      );

  /// The editable fields (what the server accepts on create and update).
  Map<String, dynamic> toJson() => {
        'category': category,
        'relation': relation.trim(),
        'english': english.trim(),
        'thai': thai.trim(),
        'hanzi': hanzi.trim(),
        'teochew': teochew.trim(),
        'hainan': hainan.trim(),
        'note': (note ?? '').trim().isEmpty ? null : note!.trim(),
      };
}

import 'dart:convert';
import 'dart:typed_data';

enum Gender { male, female }

class Person {
  Person({
    required this.id,
    required this.name,
    required this.gender,
    this.fullName = '',
    this.birthYear,
    this.alive = true,
    this.fatherId,
    this.motherId,
    List<String>? spouseIds,
    this.photo,
    this.seq = 0,
  }) : spouseIds = spouseIds ?? [];

  final String id;

  /// Nickname (ชื่อเล่น), shown big on the card.
  String name;

  /// Full name (ชื่อ-นามสกุล), optional.
  String fullName;
  Gender gender;
  int? birthYear;

  /// A birth year the server accepts (1000-3000), else null ("unknown").
  /// Half-typed input ("1", "19", "199") counts as unknown, not as year 1.
  static int? cleanYear(int? y) => y != null && y >= 1000 && y <= 3000 ? y : null;

  /// Birth year from what was typed: a year, or (when [asAge]) an age now.
  /// A Thai Buddhist-era year (e.g. 2537) becomes the Christian-era one
  /// (1994). Anything else unusable gives null.
  static int? birthYearFrom(String text, {bool asAge = false, int? thisYear}) {
    final n = int.tryParse(text.trim());
    if (n == null) return null;
    final now = thisYear ?? DateTime.now().year;
    if (asAge) return n >= 0 && n <= 150 ? cleanYear(now - n) : null;
    return cleanYear(n >= 2400 && n <= now + 543 ? n - 543 : n);
  }
  bool alive;
  String? fatherId;
  String? motherId;
  /// Husbands or wives, in the order they were added (first = main spouse).
  final List<String> spouseIds;

  /// The first spouse, or null.
  String? get spouseId => spouseIds.isEmpty ? null : spouseIds.first;
  Uint8List? photo;

  /// Creation order, used as an age tie-breaker (lower = treated as older).
  int seq;

  bool get isMale => gender == Gender.male;

  /// Age in [year] (default: this year), or null without a birth year.
  int? ageIn([int? year]) {
    if (birthYear == null) return null;
    final a = (year ?? DateTime.now().year) - birthYear!;
    return a < 0 ? null : a;
  }

  /// Nickname, or the full name when there is no nickname.
  String get displayName => name.trim().isNotEmpty ? name : fullName;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'fullName': fullName,
        'gender': gender.name,
        'birthYear': birthYear,
        'alive': alive,
        'fatherId': fatherId,
        'motherId': motherId,
        'spouseIds': spouseIds,
        'photo': photo == null ? null : base64Encode(photo!),
        'seq': seq,
      };

  factory Person.fromJson(Map<String, dynamic> j) => Person(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        fullName: j['fullName'] as String? ?? '',
        gender: j['gender'] == 'female' ? Gender.female : Gender.male,
        // Older saves may hold a half-typed year (e.g. 1): drop it.
        birthYear: cleanYear((j['birthYear'] as num?)?.toInt()),
        alive: j['alive'] as bool? ?? true,
        fatherId: j['fatherId'] as String?,
        motherId: j['motherId'] as String?,
        spouseIds: [
          ...List<String>.from(j['spouseIds'] as List? ?? const []),
          // Saves from before multiple spouses were supported.
          if (j['spouseIds'] == null && j['spouseId'] != null) j['spouseId'] as String,
        ],
        photo: j['photo'] == null ? null : base64Decode(j['photo'] as String),
        seq: j['seq'] as int? ?? 0,
      );
}

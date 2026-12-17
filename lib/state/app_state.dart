import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/sample_family.dart';
import '../i18n.dart';
import '../kinship/engine.dart';
import '../kinship/terms.dart';
import '../models/family.dart';
import '../sync/sync.dart';

enum TermLang { thai, teochew, hainan, all }

/// Visual skins for the family tree.
enum TreeStyle {
  storybook,
  lantern,
  ink,
  galaxy,

  /// Small nodes that fit the whole family on one screen.
  compact;

  bool get isCompact => this == compact;
}

const levelCount = 5;
const questionsPerLevel = 8;
const allBadges = [
  'first',
  'streak5',
  'streak10',
  'paternal',
  'maternal',
  'hainan',
  'collector',
  'builder',
  'allstars',
];

class AppState extends ChangeNotifier implements SyncHost {
  AppState({http.Client? syncClient, Duration? syncPoll = const Duration(seconds: 30), Duration syncDelay = const Duration(milliseconds: 1500)}) {
    sync = SyncController(this, client: syncClient, pollEvery: syncPoll, pushDelay: syncDelay)..addListener(notifyListeners);
  }

  /// Server account and sync (see lib/sync/sync.dart).
  late final SyncController sync;

  // ---------- data ----------
  Family family = Family();
  final Family sample = buildSampleFamily();

  /// Which family the tree screen shows.
  bool showSample = false;
  Family get shownFamily => showSample ? sample : family;
  KinshipEngine engineFor(Family f) => KinshipEngine(f);

  // ---------- settings ----------
  UiLang uiLang =
      PlatformDispatcher.instance.locale.languageCode == 'th' ? UiLang.th : UiLang.en;
  TermLang termLang = TermLang.teochew;
  TermLang quizLang = TermLang.teochew;
  bool sound = true;
  bool reduceMotion = false;
  bool dark = false;
  TreeStyle treeStyle = TreeStyle.storybook;

  // ---------- progress ----------
  int points = 0;
  int streak = 0;
  int bestStreak = 0;
  int hainanCorrect = 0;
  int addedPeople = 0;
  final Map<int, int> stars = {};
  final Set<String> badges = {};
  final Set<String> cards = {};

  bool levelUnlocked(int i) => i == 0 || (stars[i - 1] ?? 0) > 0;

  /// Number of distinct collectible cards (all real terms except "self").
  static final collectibleKeys =
      kinTermList.where((t) => t.key != 'self').map((t) => t.key).toList();

  SharedPreferences? _prefs;
  Timer? _saveTimer;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    try {
      final fj = p.getString('family');
      if (fj != null) family = Family.fromJson(jsonDecode(fj));
      final sj = p.getString('settings');
      if (sj != null) {
        final s = jsonDecode(sj) as Map<String, dynamic>;
        uiLang = UiLang.values.byName(s['uiLang'] ?? uiLang.name);
        termLang = TermLang.values.byName(s['termLang'] ?? termLang.name);
        quizLang = TermLang.values.byName(s['quizLang'] ?? quizLang.name);
        sound = s['sound'] ?? true;
        reduceMotion = s['reduceMotion'] ?? false;
        dark = s['dark'] ?? false;
        treeStyle = TreeStyle.values.asNameMap()[s['treeStyle']] ?? TreeStyle.storybook;
      }
      final pj = p.getString('progress');
      if (pj != null) {
        final s = jsonDecode(pj) as Map<String, dynamic>;
        points = s['points'] ?? 0;
        bestStreak = s['bestStreak'] ?? 0;
        hainanCorrect = s['hainanCorrect'] ?? 0;
        addedPeople = s['addedPeople'] ?? 0;
        (s['stars'] as Map? ?? {})
            .forEach((k, v) => stars[int.parse(k as String)] = v as int);
        badges.addAll(List<String>.from(s['badges'] ?? const []));
        cards.addAll(List<String>.from(s['cards'] ?? const []));
      }
    } catch (e) {
      debugPrint('load failed: $e');
    }
    await sync.load(p);
    notifyListeners();
  }

  // ---------- SyncHost ----------
  @override
  Family get syncFamily => family;

  @override
  void applyServerFamily(Family f) {
    // Keep my own place in the tree when the server has none for me.
    if (f.meId == null && family.meId != null && f.people.containsKey(family.meId)) f.meId = family.meId;
    family = f;
    _changed();
  }

  @override
  Map<String, dynamic> get progressJson => {
        'points': points,
        'bestStreak': bestStreak,
        'hainanCorrect': hainanCorrect,
        'addedPeople': addedPeople,
        'stars': stars.map((k, v) => MapEntry('$k', v)),
        'badges': badges.toList(),
        'cards': cards.toList(),
      };

  @override
  void applyServerProgress(Map<String, dynamic> s) {
    points = s['points'] as int? ?? points;
    bestStreak = s['bestStreak'] as int? ?? bestStreak;
    hainanCorrect = s['hainanCorrect'] as int? ?? hainanCorrect;
    addedPeople = s['addedPeople'] as int? ?? addedPeople;
    (s['stars'] as Map? ?? {}).forEach((k, v) => stars[int.parse(k as String)] = v as int);
    badges.addAll(List<String>.from(s['badges'] as List? ?? const []));
    cards.addAll(List<String>.from(s['cards'] as List? ?? const []));
    _changed();
  }

  void _changed() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  /// Writes pending changes now (used by tests and on app pause).
  Future<void> flush() async {
    _saveTimer?.cancel();
    await _save();
  }

  Future<void> _save() async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    await p.setString('family', jsonEncode(family.toJson()));
    await p.setString(
        'settings',
        jsonEncode({
          'uiLang': uiLang.name,
          'termLang': termLang.name,
          'quizLang': quizLang.name,
          'sound': sound,
          'reduceMotion': reduceMotion,
          'dark': dark,
          'treeStyle': treeStyle.name,
        }));
    await p.setString('progress', jsonEncode(progressJson));
  }

  // ---------- settings setters ----------
  void setUiLang(UiLang v) {
    uiLang = v;
    _changed();
  }

  void setTermLang(TermLang v) {
    termLang = v;
    _changed();
  }

  void setQuizLang(TermLang v) {
    quizLang = v;
    _changed();
  }

  void setSound(bool v) {
    sound = v;
    _changed();
  }

  void setReduceMotion(bool v) {
    reduceMotion = v;
    _changed();
  }

  void setTreeStyle(TreeStyle v) {
    treeStyle = v;
    _changed();
  }

  void setDark(bool v) {
    dark = v;
    _changed();
  }

  void setShowSample(bool v) {
    showSample = v;
    notifyListeners();
  }


  // ---------- family editing ----------
  /// Runs [fn] on the shown family. Edits to the sample are kept in memory only.
  List<String> editFamily(void Function(Family f) fn, {bool added = false}) {
    fn(shownFamily);
    final earned = <String>[];
    if (added && !showSample) {
      addedPeople++;
      if (addedPeople >= 10) earned.addAll(_award('builder'));
    }
    if (!showSample) sync.familyChanged();
    if (added && !showSample) sync.progressChanged();
    _changed();
    return earned;
  }

  void replaceFamily(Family f) {
    family = f;
    showSample = false;
    sync.familyChanged();
    _changed();
  }

  // ---------- quiz progress ----------
  /// Records an answer. Returns the badges newly earned.
  List<String> recordAnswer({
    required bool correct,
    required String cardKey,
    required TermLang lang,
  }) {
    final earned = <String>[];
    if (correct) {
      streak++;
      points += 10 + (streak - 1) * 2;
      if (streak > bestStreak) bestStreak = streak;
      earned.addAll(_award('first'));
      if (streak >= 5) earned.addAll(_award('streak5'));
      if (streak >= 10) earned.addAll(_award('streak10'));
      if (lang == TermLang.hainan) {
        hainanCorrect++;
        if (hainanCorrect >= 20) earned.addAll(_award('hainan'));
      }
      if (kinTerms.containsKey(cardKey)) cards.add(cardKey);
      if (cards.length >= 15) earned.addAll(_award('collector'));
    } else {
      streak = 0;
    }
    if (correct) sync.progressChanged();
    _changed();
    return earned;
  }

  /// Saves the stars for a level. Returns (newly unlocked?, badges earned).
  (bool, List<String>) finishLevel(int level, int correct) {
    final s = correct >= questionsPerLevel
        ? 3
        : correct >= (questionsPerLevel * 0.75).ceil()
            ? 2
            : correct >= questionsPerLevel ~/ 2
                ? 1
                : 0;
    final wasUnlocked = level + 1 < levelCount && levelUnlocked(level + 1);
    if (s > (stars[level] ?? 0)) stars[level] = s;
    final nowUnlocked = level + 1 < levelCount && levelUnlocked(level + 1);
    final earned = <String>[];
    if ((stars[1] ?? 0) >= 3) earned.addAll(_award('paternal'));
    if ((stars[2] ?? 0) >= 3) earned.addAll(_award('maternal'));
    if (List.generate(levelCount, (i) => stars[i] ?? 0).every((v) => v >= 3)) {
      earned.addAll(_award('allstars'));
    }
    sync.progressChanged();
    _changed();
    return (!wasUnlocked && nowUnlocked, earned);
  }

  int lastLevelStars(int level) => stars[level] ?? 0;

  List<String> _award(String id) => badges.add(id) ? [id] : const [];

  void resetProgress() {
    points = streak = bestStreak = hainanCorrect = addedPeople = 0;
    stars.clear();
    badges.clear();
    cards.clear();
    _changed();
  }

  void resetFamily() {
    family = Family();
    sync.familyChanged();
    _changed();
  }
}

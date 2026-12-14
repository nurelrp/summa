// Saved progress: stars, best scores, seen chapter intros, settings, records, streak, daily tasks, stats and achievements.
// The JSON is the same as the web version's localStorage 'summa.v1'.
import 'dart:convert';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';
import 'logic.dart';

class Save {
  static const _key = 'summa.v1';
  SharedPreferences? _prefs;
  Map<String, int> stars = {}, best = {}, daily = {};
  Set<int> seen = {};
  bool sound = true, music = false, vibrate = true, tutorial = false;
  String theme = 'auto'; // auto | light | dark
  String look = 'classic'; // classic | bright (Settings → Style)
  String? lang; // null = follow the device
  String name = ''; // the leaderboard name
  int marathon = 0, endless = 0, endlessChains = 0, bonusHints = 0, bonusHammers = 0, coins = 0;
  String skin = 'classic'; // tile colours, bought in the shop
  List<String> skins = ['classic'];
  String streakLast = '';
  int streakCount = 0, streakBest = 0;
  String missionsDay = '';
  List<int> missionsHave = [0, 0, 0];
  bool missionsClaimed = false;
  Map<String, int> stats = {};
  Map<String, String> ach = {};
  bool remind = false; // the evening reminder (Android), a setting of this device
  int remindAt = 19 * 60; // minutes after midnight
  String week = ''; // the league week (its Monday) the points below belong to
  int weekPts = 0, at = 0; // at: when the save last changed, for joining it with the cloud copy
  static void Function()? onStore; // the cloud copy follows every change (cloud.dart)

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final raw = _prefs!.getString(_key);
      if (raw == null) return;
      fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (_migrated) store();
    } catch (_) {/* a broken save starts fresh */}
  }

  bool _migrated = false;

  void fromJson(Map<String, dynamic> j) {
    _migrated = false;
    Map<String, int> ints(Object? m) => {for (final e in ((m as Map?) ?? {}).entries) '${e.key}': (e.value as num).toInt()};
    stars = ints(j['stars']);
    best = ints(j['best']);
    daily = ints(j['daily']);
    seen = {for (final e in ((j['seen'] as Map?) ?? {}).entries) if (e.value == true || e.value == 1) int.parse('${e.key}')};
    sound = j['sound'] as bool? ?? true;
    marathon = (j['marathon'] as num?)?.toInt() ?? 0;
    music = j['music'] as bool? ?? false;
    vibrate = j['vibrate'] as bool? ?? true;
    theme = const ['auto', 'light', 'dark'].contains(j['theme']) ? j['theme'] as String : 'auto';
    look = j['look'] == 'bright' ? 'bright' : 'classic';
    lang = const ['ru', 'en', 'ky'].contains(j['lang']) ? j['lang'] as String : null;
    endless = (j['endless'] as num?)?.toInt() ?? 0;
    endlessChains = (j['endlessChains'] as num?)?.toInt() ?? 0;
    bonusHints = (j['bonusHints'] as num?)?.toInt() ?? 0;
    bonusHammers = (j['bonusHammers'] as num?)?.toInt() ?? 0;
    coins = (j['coins'] as num?)?.toInt() ?? 0;
    skin = j['skin'] is String ? j['skin'] as String : 'classic';
    skins = [for (final s in (j['skins'] as List?) ?? const ['classic']) '$s'];
    tutorial = j['tutorial'] as bool? ?? false;
    name = j['name'] is String ? j['name'] as String : '';
    final st = j['streak'] as Map?;
    streakLast = st?['last'] as String? ?? '';
    streakCount = (st?['count'] as num?)?.toInt() ?? 0;
    streakBest = (st?['best'] as num?)?.toInt() ?? 0;
    final m = j['missions'] as Map?;
    missionsDay = m?['day'] as String? ?? '';
    final have = (m?['have'] as List?) ?? const [];
    missionsHave = [for (var i = 0; i < 3; i++) i < have.length ? (have[i] as num).toInt() : 0];
    missionsClaimed = m?['claimed'] as bool? ?? false;
    stats = ints(j['stats']);
    // coins came in 1.4: 5 for every star won before
    if (j['v'] != null && j['coins'] == null) {
      coins = stars.values.fold(0, (a, b) => a + b) * 5;
      _migrated = true;
    }
    ach = {for (final e in ((j['ach'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'};
    remind = j['remind'] as bool? ?? false;
    remindAt = (j['remindAt'] as num?)?.toInt() ?? 19 * 60;
    week = j['week'] is String ? j['week'] as String : '';
    weekPts = (j['weekPts'] as num?)?.toInt() ?? 0;
    at = (j['at'] as num?)?.toInt() ?? 0;
    if (j['v'] == null) {
      // chapter 10 «Плюс-минус» was inserted before the finale: the old levels 91–100 are now 101–110
      for (var n = 100; n >= 91; n--) {
        for (final map in [stars, best]) {
          final v = map.remove('$n');
          if (v != null) map['${n + 10}'] = v;
        }
      }
      if (seen.remove(9)) seen.add(10);
      _migrated = true;
    }
  }

  Map<String, dynamic> toJson() => {
        'v': 2,
        'stars': stars,
        'best': best,
        'daily': daily,
        'seen': {for (final s in seen) '$s': true},
        'sound': sound,
        'marathon': marathon,
        'music': music,
        'vibrate': vibrate,
        'theme': theme,
        'look': look,
        'lang': lang,
        'endless': endless,
        'endlessChains': endlessChains,
        'streak': {'last': streakLast, 'count': streakCount, 'best': streakBest},
        'bonusHints': bonusHints,
        'bonusHammers': bonusHammers,
        'coins': coins,
        'skin': skin,
        'skins': skins,
        'missions': {'day': missionsDay, 'have': missionsHave, 'claimed': missionsClaimed},
        'stats': stats,
        'ach': ach,
        'tutorial': tutorial,
        'name': name,
        'remind': remind,
        'remindAt': remindAt,
        'week': week,
        'weekPts': weekPts,
        'at': at,
      };

  void store() {
    at = DateTime.now().millisecondsSinceEpoch;
    write();
    onStore?.call();
  }

  // writes without marking a change (after joining with the cloud copy)
  void write() => _prefs?.setString(_key, jsonEncode(toJson()));

  int starsOf(int n) => stars['$n'] ?? 0;
  int get totalStars => stars.values.fold(0, (a, b) => a + b);
  int stat(String k) => stats[k] ?? 0;
  void addStat(String k, int v) => stats[k] = stat(k) + v;
  void earn(int n) {
    coins += n;
    addStat('coinsEarned', n);
  }
  // points for the weekly league; a new week starts from zero
  void leaguePts(int n) {
    final w = weekStart();
    if (week != w) {
      week = w;
      weekPts = 0;
    }
    weekPts += math.max(0, n);
  }

  int get nextLevel {
    for (final l in levels) {
      if (starsOf(l.n) == 0) return l.n;
    }
    return levels.length;
  }

  // the streak counts while the last solved day is today or yesterday
  int get liveStreak => streakLast == today() || streakLast == dayString(-1) ? streakCount : 0;
}

final save = Save();

// the puzzle of the day: the same hard level and the same board for everyone on that date
String dayString([int offset = 0]) {
  final n = DateTime.now(), d = DateTime(n.year, n.month, n.day + offset);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

String today() => dayString();

int dayNum() {
  final d = DateTime.now();
  return DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
}

// the Monday of this week in Bishkek time, as 2026-12-14 (the league weeks)
String weekStart([DateTime? now]) {
  final d = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 6));
  return DateTime.utc(d.year, d.month, d.day - (d.weekday - 1)).toIso8601String().substring(0, 10);
}

Level dailyLevel() => levels[40 + (dayNum() * 37) % 60];

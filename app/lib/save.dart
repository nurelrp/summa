// Saved progress: stars, best scores, seen chapter intros, sound, marathon record, solved daily puzzles.
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'logic.dart';

class Save {
  static const _key = 'summa.v1';
  SharedPreferences? _prefs;
  Map<String, int> stars = {}, best = {}, daily = {};
  Set<int> seen = {};
  bool sound = true;
  int marathon = 0;

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final raw = _prefs!.getString(_key);
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      Map<String, int> ints(String k) => {for (final e in ((j[k] as Map?) ?? {}).entries) '${e.key}': (e.value as num).toInt()};
      stars = ints('stars');
      best = ints('best');
      daily = ints('daily');
      seen = {for (final e in ((j['seen'] as Map?) ?? {}).entries) if (e.value == true || e.value == 1) int.parse('${e.key}')};
      sound = j['sound'] as bool? ?? true;
      marathon = (j['marathon'] as num?)?.toInt() ?? 0;
    } catch (_) {/* a broken save starts fresh */}
  }

  void store() {
    _prefs?.setString(
        _key,
        jsonEncode({
          'stars': stars,
          'best': best,
          'daily': daily,
          'seen': {for (final s in seen) '$s': true},
          'sound': sound,
          'marathon': marathon,
        }));
  }

  int starsOf(int n) => stars['$n'] ?? 0;
  int get totalStars => stars.values.fold(0, (a, b) => a + b);
  int get nextLevel {
    for (final l in levels) {
      if (starsOf(l.n) == 0) return l.n;
    }
    return levels.length;
  }
}

final save = Save();

// the puzzle of the day: the same hard level and the same board for everyone on that date
String today() {
  final d = DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

int dayNum() {
  final d = DateTime.now();
  return DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
}

Level dailyLevel() => levels[40 + (dayNum() * 37) % 60];

// The cloud copy joins saves exactly like the web version (mergeSave in cloud.js) and counts league weeks the same way.
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:summa/cloud.dart';
import 'package:summa/save.dart';

void main() {
  test('league weeks start on Monday in Bishkek time', () {
    expect(weekStart(DateTime.parse('2026-12-14T03:00:00Z')), '2026-12-14');
    expect(weekStart(DateTime.parse('2026-12-13T17:59:00Z')), '2026-12-07');
    expect(weekStart(DateTime.parse('2026-12-13T18:01:00Z')), '2026-12-14');
  });

  test('saves join like the web version', () {
    final a = {'at': 2, 'stars': {'1': 3, '2': 1}, 'best': {'1': 500}, 'stats': {'chains': 10}, 'coins': 50, 'skins': ['classic'], 'sound': false,
      'streak': {'last': '2026-12-13', 'count': 3, 'best': 5}, 'missions': {'day': '2026-12-14', 'have': [1, 0, 2], 'claimed': false},
      'week': '2026-12-14', 'weekPts': 40, 'ach': {'a': 'x'}};
    final b = {'at': 5, 'stars': {'2': 3, '3': 2}, 'best': {'1': 900}, 'stats': {'chains': 7, 'ice': 4}, 'coins': 20, 'skins': ['neon'], 'sound': true,
      'streak': {'last': '2026-12-14', 'count': 4, 'best': 4}, 'missions': {'day': '2026-12-14', 'have': [0, 3, 1], 'claimed': true},
      'week': '2026-12-07', 'weekPts': 99, 'ach': {'b': 'y'}};
    // the output of mergeSave(a, b) in cloud.js for the same two saves
    const web = '{"at":5,"stars":{"1":3,"2":3,"3":2},"best":{"1":900},"stats":{"chains":10,"ice":4},"coins":20,"skins":["classic","neon"],"sound":false,'
        '"streak":{"last":"2026-12-14","count":4,"best":5},"missions":{"day":"2026-12-14","have":[1,3,2],"claimed":true},"week":"2026-12-14","weekPts":40,'
        '"ach":{"b":"y","a":"x"},"daily":{},"seen":{},"marathon":0,"endless":0,"endlessChains":0}';
    final mine = mergeSave(a, b);
    expect(mine, jsonDecode(web));
  });

  test('a joined save loads back with the device settings kept', () {
    final s = Save()..sound = false..coins = 7..at = 1;
    s.stars['5'] = 2;
    final remote = Save()..coins = 99..at = 9..sound = true;
    remote.stars['6'] = 3;
    s.fromJson(mergeSave(s.toJson(), remote.toJson()));
    expect(s.sound, false);
    expect(s.coins, 99);
    expect(s.stars, {'5': 2, '6': 3});
  });
}

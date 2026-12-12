// Save migration, today's tasks, the streak and achievements.
import 'package:flutter_test/flutter_test.dart';
import 'package:summa/progress.dart';
import 'package:summa/save.dart';

void main() {
  test('an old save moves the finale from levels 91–100 to 101–110', () {
    final s = Save()
      ..fromJson({
        'stars': {'1': 3, '91': 2, '100': 1},
        'best': {'91': 900, '95': 1200},
        'seen': {'0': true, '9': true},
        'sound': false,
        'marathon': 5000,
      });
    expect(s.stars, {'1': 3, '101': 2, '110': 1});
    expect(s.best, {'101': 900, '105': 1200});
    expect(s.seen, {0, 10});
    expect(s.sound, false);
    expect(s.marathon, 5000);
    expect(s.music, false);
    expect(s.vibrate, true);
    expect(s.theme, 'auto');
    expect(s.toJson()['v'], 2);
  });

  test('a new save is not migrated again', () {
    final s = Save()..fromJson({'v': 2, 'stars': {'95': 3}, 'seen': {'9': true}});
    expect(s.stars, {'95': 3});
    expect(s.seen, {9});
  });

  test('the save survives a round trip', () {
    final a = Save()
      ..fromJson({'v': 2, 'theme': 'dark', 'lang': 'en', 'streak': {'last': '2026-12-11', 'count': 4, 'best': 9}, 'missions': {'day': '2026-12-12', 'have': [1, 0, 2], 'claimed': false}, 'ach': {'share': '2026-12-12'}, 'stats': {'chains': 7}});
    final b = Save()..fromJson(a.toJson());
    expect(b.toJson(), a.toJson());
    expect(b.streakCount, 4);
    expect(b.missionsHave, [1, 0, 2]);
    expect(b.stat('chains'), 7);
  });

  test('three different tasks a day, the same for everyone', () {
    final a = todayTasks(20000), b = todayTasks(20000);
    expect(a.map((t) => t.id), b.map((t) => t.id));
    expect(a.map((t) => t.id).toSet().length, 3);
    final days = {for (var d = 20000; d < 20030; d++) todayTasks(d).map((t) => t.id).join()};
    expect(days.length, greaterThan(10));
  });

  test('the daily streak grows on consecutive days and gives a hint every 7', () {
    save.fromJson({'v': 2, 'streak': {'last': dayString(-1), 'count': 6, 'best': 6}});
    final r = Reporter()..dailyWin();
    expect(save.streakCount, 7);
    expect(save.streakBest, 7);
    expect(save.bonusHints, 1);
    expect(r.toasts.length, 1);
    r.check();
    expect(save.ach.containsKey('streak7'), true);
    Reporter().dailyWin(); // the same day again changes nothing
    expect(save.streakCount, 7);
    save.fromJson({'v': 2, 'streak': {'last': dayString(-3), 'count': 5, 'best': 5}});
    Reporter().dailyWin();
    expect(save.streakCount, 1);
    expect(save.streakBest, 5);
  });

  test('tasks count up, and all three give one bonus hint', () {
    save.fromJson({'v': 2});
    final tasks = todayTasks();
    final r = Reporter();
    for (final t in tasks) {
      switch (t.id) {
        case 'chain6':
          r.move(len: 6);
        case 'bombs':
          r.move(len: 5, blasts: 3);
        case 'levels':
          r.levelWin(stars: 1, noHints: false, noHelp: false, chapter: 0);
          r.levelWin(stars: 1, noHints: false, noHelp: false, chapter: 0);
        case 'stars3':
          r.levelWin(stars: 3, noHints: false, noHelp: false, chapter: 0);
        case 'nohint':
          r.levelWin(stars: 1, noHints: true, noHelp: false, chapter: 0);
        case 'score':
          r.move(len: 3, gained: 2000);
          r.move(len: 3, gained: 2000);
        case 'ice':
          r.move(len: 3, ice: 20);
        case 'marathon':
          r.marathonEnd();
        case 'daily':
          r.dailyWin();
        case 'x2':
          r.move(len: 3, x2: true);
      }
    }
    expect(tasksDone, 3);
    expect(save.missionsClaimed, true);
    expect(save.bonusHints, greaterThanOrEqualTo(1));
    r.check();
    expect(save.ach.containsKey('tasks'), true);
    expect([for (var i = 0; i < 3; i++) save.missionsHave[i] <= tasks[i].need].every((x) => x), true);
  });
}

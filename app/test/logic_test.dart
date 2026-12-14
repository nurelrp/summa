// The Dart rules must behave exactly like the web version (logic.js): same random numbers, same levels,
// same boards and the same results move by move. fixture.json was recorded from logic.js.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:summa/logic.dart';

String board(Game g) => [
      for (final row in g.board)
        for (final t in row)
          t == null
              ? '.'
              : t.t == Kind.stone
                  ? 'S${t.hp}'
                  : t.t == Kind.gem
                      ? 'G'
                      : '${t.v}${t.lock ? 'L' : ''}${t.timer > 0 ? 'T${t.timer}' : ''}${t.bomb ? 'B' : ''}${t.x2 ? 'X' : ''}'
    ].join(' ');

void main() {
  final fx = jsonDecode(File('test/fixture.json').readAsStringSync()) as Map<String, dynamic>;

  test('random numbers match mulberry32 in JavaScript', () {
    final r = rng(12345);
    for (final v in fx['seq'] as List) {
      expect(r(), closeTo((v as num).toDouble(), 1e-15));
    }
  });

  test('all levels match the web version', () {
    final js = fx['levels'] as List;
    expect(levels.length, js.length);
    for (var i = 0; i < js.length; i++) {
      final j = js[i] as Map<String, dynamic>, l = levels[i];
      final g = j['goals'] as Map<String, dynamic>;
      String? grid(Grid? x) => x?.expand((r) => r).join('');
      final where = 'level ${l.n}';
      expect(l.rule.name, j['rule'], reason: where);
      expect(l.target, j['target'], reason: where);
      expect(l.moves, j['moves'], reason: where);
      expect(l.timer, j['timer'], reason: where);
      expect(grid(l.ice), j['ice'], reason: '$where ice');
      expect(grid(l.stones), j['stones'], reason: '$where stones');
      expect(grid(l.locks), j['locks'], reason: '$where locks');
      expect(l.portals?.map((p) => p.join(',')).join(';'), j['portals'], reason: '$where portals');
      expect(l.goals.score, g['score'], reason: '$where score');
      expect(l.goals.gems, g['gems'], reason: '$where gems');
      expect(l.goals.timers, g['timers'], reason: '$where timers');
      expect(l.goals.ice, g['ice'] == true, reason: '$where ice goal');
      expect(l.goals.stones, g['stones'] == true, reason: '$where stones goal');
      expect(l.goals.locks, g['locks'] == true, reason: '$where locks goal');
      final d = g['digit'] as Map<String, dynamic>?;
      expect(l.goals.digit?.v, d?['v'], reason: '$where digit');
      expect(l.goals.digit?.count, d?['count'], reason: '$where digit count');
    }
  });

  test('level codes are the same as in the web version', () {
    for (final cj in fx['codes'] as List) {
      final n = cj['n'] as int, code = cj['code'] as String;
      expect(encodeLevel(levels[n - 1]), code, reason: 'code of level $n');
      expect(codeSeed(code), cj['seed'], reason: 'seed of level $n');
      final L = decodeLevel('https://summa-ten.vercel.app/#lvl=$code')!;
      expect(encodeLevel(L), code, reason: 'level $n back from its code');
      expect(board(Game(L, codeSeed(code))), cj['board'], reason: 'board of level $n from its code');
    }
    for (final b in fx['badCodes'] as List) {
      expect(decodeLevel(b as String), isNull, reason: 'broken code "$b"');
    }
  });

  test('games play out move by move exactly like the web version', () {
    for (final gj in fx['games'] as List) {
      final n = gj['n'] as int, steps = (gj['steps'] as List).cast<String>();
      final g = Game(buildLevels()[n - 1], gj['seed'] as int);
      expect(board(g), steps[0], reason: 'level $n start');
      for (var i = 1; i < steps.length; i++) {
        final p = bestChain(g)!;
        g.play(p);
        final got = '${p.map((q) => '${q.r},${q.c}').join(';')}|${g.score}|${g.moves}|${board(g)}';
        expect(got, steps[i], reason: 'level $n move $i');
      }
    }
  });

  test('the bot wins the first level of every chapter with the players\' moves', () {
    for (var ch = 0; ch < chapters.length; ch++) {
      var wins = 0;
      for (var s = 0; s < 5; s++) {
        final g = Game(buildLevels()[ch * 10], 100 + s);
        while (!g.won() && !g.lost()) {
          final p = bestChain(g);
          if (p == null) break;
          g.play(p);
        }
        if (g.won()) wins++;
      }
      expect(wins, greaterThanOrEqualTo(3), reason: 'chapter ${ch + 1}');
    }
  });

  test('undo puts the game back exactly, random numbers included', () {
    for (final n in [5, 66, 95, 108]) {
      final g = Game(buildLevels()[n - 1], 9 + n);
      final snap = g.snapshot();
      final p = bestChain(g)!;
      g.play(p);
      final after = [g.score, g.moves, g.nextId, for (final row in g.board) for (final t in row) t?.v ?? -1];
      g.restore(snap);
      g.play(bestChain(g)!);
      expect([g.score, g.moves, g.nextId, for (final row in g.board) for (final t in row) t?.v ?? -1], after, reason: 'level $n');
    }
  });

  test('endless mode never runs out of moves and its target grows', () {
    final L = Level(0, 0, 0, 30)
      ..marathon = true
      ..endless = true
      ..target = 12;
    final g = Game(L, 3);
    for (var i = 0; i < 45; i++) {
      g.play(bestChain(g)!);
    }
    expect(g.moves, 30);
    expect(g.stage(), 5);
    expect(g.lost(), isFalse);
  });
}

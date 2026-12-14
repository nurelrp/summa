// Game rules of Numo, without any drawing. A faithful port of logic.js from the web version:
// the same random numbers, the same 150 levels, the same mechanics.

const int N = 7; // the board is N×N

// ---------- seeded random numbers (mulberry32), so a level always has the same layout ----------
int _imul(int a, int b) {
  // 32-bit multiplication that gives the same result on every platform
  final ah = (a >> 16) & 0xffff, al = a & 0xffff;
  final bh = (b >> 16) & 0xffff, bl = b & 0xffff;
  return ((al * bl) + ((((ah * bl) + (al * bh)) & 0xffff) << 16)) & 0xffffffff;
}

// callable like a function: rand(); its state is saved and restored by undo
class Rng {
  int s;
  Rng(int seed) : s = seed & 0xffffffff;
  double call() {
    s = (s + 0x6D2B79F5) & 0xffffffff;
    var t = _imul(s ^ (s >> 15), 1 | s);
    t = ((t + _imul(t ^ (t >> 7), 61 | t)) & 0xffffffff) ^ t;
    return ((t ^ (t >> 14)) & 0xffffffff) / 4294967296;
  }
}

Rng rng(int seed) => Rng(seed);

// ---------- the rules a chain can follow ----------
enum Rule { sum, prod, mult, ladder, alt, div, mirror }

class RuleInfo {
  final String name, op;
  final int min;
  final String Function(int t) text, desc;
  const RuleInfo(this.name, this.op, this.min, this.text, this.desc);
}

final Map<Rule, RuleInfo> rules = {
  Rule.sum: RuleInfo('Сумма', 'Σ', 2, (t) => 'Сумма цепочки должна быть ровно $t', (t) => 'сложите цифры цепочки'),
  Rule.prod: RuleInfo('Произведение', '×', 2, (t) => 'Цифры цепочки перемножаются — должно получиться ровно $t', (t) => 'перемножьте цифры цепочки'),
  Rule.mult: RuleInfo('Кратность', '÷', 3, (t) => 'Сумма цепочки из 3+ плиток должна делиться на $t', (t) => 'сумма 3+ плиток без остатка'),
  Rule.ladder: RuleInfo('Лесенка', '↗', 3, (t) => 'Цифры идут подряд по одной: 3-4-5 или 8-7-6. Минимум $t плитки', (t) => 'цифры подряд, от $t плиток'),
  Rule.alt: RuleInfo('Плюс-минус', '±', 3, (t) => 'Знаки чередуются: первая цифра плюс, вторая минус, третья плюс… Должно получиться ровно $t', (t) => 'плюс, минус, плюс… от 3 плиток'),
  Rule.div: RuleInfo('Деление', ':', 2, (t) => 'Первая цифра делится на следующие по очереди без остатка — должно получиться ровно $t', (t) => 'делите по очереди без остатка'),
  Rule.mirror: RuleInfo('Зеркало', '⇆', 3, (t) => 'Цифры читаются одинаково с обеих сторон (3-5-3, 2-4-4-2), а сумма ровно $t', (t) => 'одинаково с обеих сторон'),
};

// the value of a chain under the alternating rule: 7 − 2 + 4 − 1 …
int altSum(List<int> vals) {
  var a = 0;
  for (var i = 0; i < vals.length; i++) {
    a += i.isOdd ? -vals[i] : vals[i];
  }
  return a;
}

// the value of a chain under the division rule: 8 : 2 : 2 = 2; null once a step leaves a remainder
int? divOf(List<int> vals) {
  var a = vals[0];
  for (var i = 1; i < vals.length; i++) {
    if (a % vals[i] != 0) return null;
    a ~/= vals[i];
  }
  return a;
}

// 3-5-3 and 2-4-4-2 read the same from both ends
bool isMirror(List<int> vals) {
  for (var i = 0; i < vals.length; i++) {
    if (vals[i] != vals[vals.length - 1 - i]) return false;
  }
  return true;
}

String ruleTitle(Level l) => switch (l.rule) {
      Rule.mult => 'Кратно ${l.target}',
      Rule.ladder => 'Лесенка из ${l.target}+',
      _ => '${rules[l.rule]!.name} = ${l.target}',
    };

int minLen(Level l) => l.rule == Rule.ladder ? l.target : rules[l.rule]!.min;

// ---------- chapters ----------
class Chapter {
  final String name, about;
  const Chapter(this.name, this.about);
}

const chapters = [
  Chapter('Сумма', 'Соединяйте соседние плитки, в том числе по диагонали, чтобы сумма цифр была ровно равна цели.'),
  Chapter('Лёд', 'Под некоторыми плитками лёд. Он трескается, когда плитка над ним уходит в цепочке. Толстый лёд нужно разбить дважды.'),
  Chapter('Камни', 'Камни не двигаются и мешают плиткам падать. Камень трескается, когда цепочка проходит рядом с ним (сверху, снизу или сбоку).'),
  Chapter('Произведение', 'Новое правило: цифры цепочки перемножаются. Например, 2 × 3 × 4 = 24.'),
  Chapter('Кристаллы', 'Кристаллы нельзя брать в цепочку. Убирайте плитки под ними: кристалл засчитывается, когда опустится на самое дно или на камень.'),
  Chapter('Кратность', 'Сумма цепочки из трёх и более плиток должна делиться на число цели. Здесь собраны все механики сразу.'),
  Chapter('Замки', 'Плитку под замком нельзя брать в цепочку. Замок открывается, когда цепочка проходит рядом с ним — сверху, снизу или сбоку. Откройте все замки.'),
  Chapter('Лесенка', 'Новое правило: цифры цепочки идут подряд по одной — вверх (2-3-4-5) или вниз (9-8-7). Сумма больше не важна, важна длина.'),
  Chapter('Часовые бомбы', 'На некоторых плитках тикает счётчик. Каждый ход он уменьшается. Уберите плитку в цепочке до нуля — иначе бомба взорвётся и уровень проигран.'),
  Chapter('Плюс-минус', 'Новое правило: знаки в цепочке чередуются — первая цифра со знаком плюс, вторая с минусом, третья снова с плюсом. Например, 7 − 2 + 4 = 9. Минимум три плитки.'),
  Chapter('Финал', 'Все правила и все механики вместе: сумма, произведение, кратность и лесенка, лёд, камни, замки, бомбы и кристаллы. Самые сложные уровни игры.'),
  Chapter('Деление', 'Новое правило: первая цифра цепочки делится на следующие по очереди, и каждый раз без остатка. Например, 8 : 2 : 2 = 2. Начинайте с большой цифры.'),
  Chapter('Порталы', 'На поле появились порталы. Плитки на двух порталах одного цвета считаются соседними: цепочка может перепрыгнуть с одного края поля на другой.'),
  Chapter('Зеркало', 'Новое правило: цифры цепочки читаются одинаково с обеих сторон, например 3-5-3 или 2-4-4-2, а их сумма равна цели. Минимум три плитки.'),
  Chapter('Испытание', 'Деление, зеркало, порталы и плюс-минус вперемешку со льдом, камнями, замками, бомбами и кристаллами. Последнее испытание игры.'),
];

// pairs of portal cells (r1, c1, r2, c2): the tiles on the two cells of a pair are neighbours
const portalSets = [
  [[3, 0, 3, 6]],
  [[0, 3, 6, 3]],
  [[0, 0, 6, 6], [0, 6, 6, 0]],
  [[1, 1, 5, 5], [1, 5, 5, 1]],
  [[2, 0, 4, 6], [4, 0, 2, 6]],
  [[3, 0, 3, 6], [0, 3, 6, 3]],
  [[0, 1, 6, 5], [6, 1, 0, 5], [3, 0, 3, 6]],
];

typedef Cell = bool Function(int r, int c);
final List<Cell> _ice = [
  (r, c) => r >= 2 && r <= 4 && c >= 2 && c <= 4,
  (r, c) => r == c || r + c == N - 1,
  (r, c) => r >= 1 && r <= 5 && c >= 1 && c <= 5 && (r == 1 || r == 5 || c == 1 || c == 5),
  (r, c) => (r + c) % 2 == 0 && r >= 3,
  (r, c) => r >= N - 2,
  (r, c) => (r >= 4 && (c <= 1 || c >= 5)) || (r == 6),
  (r, c) => r >= N - 3,
  (r, c) => r == N - 1 || c == 0 || c == N - 1,
];
final List<Cell> _stones = [
  (r, c) => r == 3 && (c == 1 || c == 5),
  (r, c) => (r == 2 || r == 4) && (c == 2 || c == 4),
  (r, c) => r == 3 && c >= 2 && c <= 4,
  (r, c) => (r == 2 || r == 5) && (c == 1 || c == 5),
  (r, c) => c == 3 && r >= 2 && r <= 4,
  (r, c) => r == 4 && c != 3,
  (r, c) => (r == 2 && c <= 2) || (r == 4 && c >= 4),
  (r, c) => (r + c == 6 && r >= 2 && r <= 4) || (r == c && r == 3),
];
final List<Cell> _locks = [
  (r, c) => r == 3,
  (r, c) => (r == 2 || r == 4) && c % 2 == 1 || r == 6 && c % 3 == 0,
  (r, c) => (c == 3 || r == 3) && !(r == 3 && c == 3),
  (r, c) => r >= 2 && r <= 5 && c >= 1 && c <= 5 && (r + c) % 2 == 0,
  (r, c) => (r + c) % 3 == 0 && r >= 2,
  (r, c) => r >= 5 && c % 2 == 0,
  (r, c) => (r == c || r + c == N - 1) && r != 3,
];
const _prodTargets = [12, 18, 24, 20, 30, 36, 28, 48, 40, 72];
const _multTargets = [5, 6, 7, 8, 9, 7, 10, 11, 9, 12];

// moves the bot needs per level (found by the web version's tools/balance.mjs); players get a quarter more
const movesTable = [
  5, 16, 6, 7, 10, 19, 7, 11, 18, 8,
  6, 9, 9, 8, 7, 8, 10, 11, 6, 9,
  4, 4, 4, 6, 5, 11, 11, 8, 8, 7,
  6, 8, 8, 5, 8, 8, 9, 5, 6, 6,
  10, 9, 8, 7, 9, 12, 8, 12, 10, 13,
  7, 6, 5, 7, 8, 12, 17, 6, 14, 10,
  6, 7, 10, 11, 6, 13, 8, 10, 8, 8,
  5, 11, 10, 7, 12, 11, 20, 16, 21, 17,
  7, 5, 8, 7, 8, 13, 10, 12, 10, 12,
  5, 6, 8, 6, 4, 9, 8, 6, 12, 9,
  10, 14, 11, 11, 9, 11, 9, 18, 6, 16,
  5, 7, 12, 10, 10, 11, 9, 10, 9, 18,
  9, 7, 8, 11, 12, 12, 16, 16, 12, 9,
  7, 17, 16, 9, 18, 14, 11, 19, 10, 8,
  4, 6, 9, 6, 9, 23, 7, 10, 7, 16,
];
int human(int m) => (m * 1.25).ceil() + 1;

typedef Grid = List<List<int>>;
Grid _grid(int Function(int r, int c) f) => List.generate(N, (r) => List.generate(N, (c) => f(r, c)));

class Goals {
  int? score, gems, timers;
  ({int v, int count})? digit;
  bool ice = false, stones = false, locks = false;
}

class Level {
  final int n, chapter, k;
  Rule rule = Rule.sum;
  int target = 10, moves, timer = 0;
  final goals = Goals();
  Grid? ice, stones, locks;
  List<List<int>>? portals;
  bool marathon = false, endless = false, custom = false; // custom: made in the constructor, opened from a code
  Level(this.n, this.chapter, this.k, this.moves);
}

List<Level> buildLevels([List<int> moves = movesTable]) {
  final out = <Level>[];
  for (var i = 0; i < moves.length; i++) {
    final ch = i ~/ 10, k = i % 10;
    // the finale used to be levels 91–100: it keeps its seeds, so its boards did not change when chapter 10 was added
    final R = rng(1000 + (ch == 10 ? i - 10 : ch == 9 ? i + 10 : i) * 7919);
    final L = Level(i + 1, ch, k, human(moves[i]));
    final g = L.goals;
    int digit() => 2 + (R() * 4).floor();
    if (ch == 0) {
      L.target = 10 + k ~/ 2;
      if (k % 3 == 0) {
        g.score = 1400 + k * 260;
      } else if (k % 3 == 1) {
        g.digit = (v: digit(), count: 10 + k);
      } else {
        g.score = 1000 + k * 180;
        g.digit = (v: digit(), count: 8 + k);
      }
    } else if (ch == 1) {
      L.target = 11 + (k * .6).floor();
      final p = _ice[k % _ice.length], thick = k >= 5;
      L.ice = _grid((r, c) => p(r, c) ? (thick && (r + c) % 3 == 0 && r % 6 != 0 && c % 6 != 0 ? 2 : 1) : 0);
      g.ice = true;
      if (k >= 7) g.digit = (v: digit(), count: 6 + (k - 7));
    } else if (ch == 2) {
      L.target = 12 + (k * .6).floor();
      final p = _stones[k % _stones.length];
      L.stones = _grid((r, c) => p(r, c) ? (k >= 4 && (r + c) % 2 == 0 ? 2 : 1) : 0);
      g.stones = true;
      g.score = 900 + k * 160;
      if (k >= 5) {
        L.ice = _grid((r, c) => (!p(r, c) && _ice[(k + 3) % _ice.length](r, c)) ? 1 : 0);
        g.ice = true;
      }
    } else if (ch == 3) {
      L.rule = Rule.prod;
      L.target = _prodTargets[k];
      if (k < 3) {
        g.score = 1500 + k * 400;
      } else if (k < 6) {
        L.ice = _grid((r, c) => _ice[k - 3](r, c) ? 1 : 0);
        g.ice = true;
      } else {
        final p = _stones[k % _stones.length];
        L.stones = _grid((r, c) => p(r, c) ? 1 : 0);
        g.stones = true;
        g.score = 1200 + k * 150;
      }
    } else if (ch == 4) {
      L.rule = k % 2 == 1 ? Rule.prod : Rule.sum;
      L.target = L.rule == Rule.sum ? 12 + k ~/ 2 : const [24, 36, 12, 48, 72][k >> 1];
      g.gems = 2 + k ~/ 4;
      if (k >= 4) {
        final p = _stones[k % _stones.length];
        L.stones = _grid((r, c) => p(r, c) ? 1 : 0);
        g.stones = true;
      }
      if (k >= 7) {
        L.ice = _grid((r, c) => ((L.stones?[r][c] ?? 0) == 0 && _ice[k % _ice.length](r, c)) ? 1 : 0);
        g.ice = true;
      }
    } else if (ch == 6) {
      L.target = 12 + k ~/ 2;
      final p = _locks[k % _locks.length];
      L.locks = _grid((r, c) => p(r, c) ? 1 : 0);
      g.locks = true;
      if (k < 4) g.digit = (v: 2 + (k % 4), count: 7 + k);
      if (k >= 4 && k < 8) g.score = 1000 + k * 150;
      if (k >= 5) {
        L.ice = _grid((r, c) => _ice[(k + 2) % 4](r, c) ? 1 : 0);
        g.ice = true;
      }
      if (k >= 8) {
        final q = _stones[k % _stones.length];
        L.stones = _grid((r, c) => q(r, c) ? 1 : 0);
        g.stones = true;
      }
    } else if (ch == 7) {
      L.rule = Rule.ladder;
      L.target = k < 4 ? 3 : 4;
      if (k % 3 == 0) {
        g.score = 700 + k * 110;
      } else if (k % 3 == 1) {
        g.digit = (v: 3 + (R() * 4).floor(), count: 6 + k ~/ 2);
      } else {
        L.ice = _grid((r, c) => _ice[k % 4](r, c) ? 1 : 0);
        g.ice = true;
      }
      if (k >= 6) g.gems = 2;
      if (k >= 8) {
        final q = _locks[k % _locks.length];
        L.locks = _grid((r, c) => q(r, c) ? 1 : 0);
        g.locks = true;
      }
    } else if (ch == 8) {
      L.rule = k % 2 == 1 ? Rule.prod : Rule.sum;
      L.target = L.rule == Rule.sum ? 12 + k ~/ 2 : const [24, 36, 12, 48, 72][k >> 1];
      g.timers = 3 + k ~/ 2;
      L.timer = 8 - k ~/ 3;
      if (k >= 4) {
        L.ice = _grid((r, c) => _ice[k % 4](r, c) ? 1 : 0);
        g.ice = true;
      }
      if (k >= 7) {
        final q = _locks[k % _locks.length];
        L.locks = _grid((r, c) => q(r, c) ? 1 : 0);
        g.locks = true;
      }
    } else if (ch == 9) {
      // plus-minus: 7 − 2 + 4 …
      L.rule = Rule.alt;
      L.target = 4 + k ~/ 2;
      if (k % 3 == 0) {
        g.score = 1500 + k * 220;
      } else if (k % 3 == 1) {
        L.ice = _grid((r, c) => _ice[(k + 4) % _ice.length](r, c) ? 1 : 0);
        g.ice = true;
      } else {
        g.digit = (v: 2 + (R() * 5).floor(), count: 10 + k ~/ 2);
      }
      if (k >= 4) {
        final q = _stones[k % _stones.length];
        L.stones = _grid((r, c) => q(r, c) ? 1 : 0);
        g.stones = true;
      }
      if (k >= 7) {
        final q = _locks[k % _locks.length];
        L.locks = _grid((r, c) => q(r, c) && (L.stones?[r][c] ?? 0) == 0 ? 1 : 0);
        g.locks = true;
      }
      if (L.stones != null && L.ice != null) L.ice = _grid((r, c) => L.stones![r][c] != 0 ? 0 : L.ice![r][c]);
    } else if (ch == 10) {
      L.rule = const [Rule.sum, Rule.prod, Rule.mult, Rule.ladder][k % 4];
      L.target = switch (L.rule) {
        Rule.sum => 14 + k ~/ 3,
        Rule.prod => const [24, 36, 48][k % 3],
        Rule.mult => const [7, 9, 11][k % 3],
        Rule.ladder => 4,
        _ => 6,
      };
      L.ice = _grid((r, c) => _ice[k % _ice.length](r, c) ? (r % 6 != 0 && c % 6 != 0 && (r + c) % 2 == 0 ? 2 : 1) : 0);
      g.ice = true;
      if (k % 2 == 0) {
        final q = _stones[k % _stones.length];
        L.stones = _grid((r, c) => q(r, c) ? 2 : 0);
        g.stones = true;
      }
      if (k % 3 == 0) g.score = 1400 + k * 120;
      if (k % 3 == 1) {
        final q = _locks[k % _locks.length];
        L.locks = _grid((r, c) => q(r, c) ? 1 : 0);
        g.locks = true;
      }
      if (k % 3 == 2) {
        g.timers = 3;
        L.timer = 7;
      }
      if (k >= 5 && k % 2 == 1) g.gems = 2;
      final st = L.stones;
      if (st != null) {
        // nothing else sits under a stone
        if (L.ice != null) L.ice = _grid((r, c) => st[r][c] != 0 ? 0 : L.ice![r][c]);
        if (L.locks != null) L.locks = _grid((r, c) => st[r][c] != 0 ? 0 : L.locks![r][c]);
      }
    } else if (ch == 11) {
      // division: 8 : 2 : 2 …
      L.rule = Rule.div;
      L.target = const [2, 3, 2, 3, 2, 3, 2, 3, 2, 3][k];
      if (k % 3 == 0) {
        g.score = 500 + k * 60;
      } else if (k % 3 == 1) {
        final vs = const {2: [2, 4, 6], 3: [3, 6, 9], 4: [4, 8]}[L.target]!;
        g.digit = (v: vs[(R() * vs.length).floor()], count: 6 + k ~/ 2);
      } else {
        L.ice = _grid((r, c) => _ice[k == 2 ? 2 : 0](r, c) ? 1 : 0);
        g.ice = true;
      }
      if (k >= 5) {
        final q = _stones[k % _stones.length];
        L.stones = _grid((r, c) => q(r, c) ? 1 : 0);
        g.stones = true;
      }
      if (k >= 8) {
        final q = _locks[k % _locks.length];
        L.locks = _grid((r, c) => q(r, c) ? 1 : 0);
        g.locks = true;
      }
    } else if (ch == 12) {
      // portals
      L.target = 11 + k ~/ 2;
      L.portals = portalSets[k % portalSets.length];
      if (k % 2 == 0) {
        L.ice = _grid((r, c) => _ice[(k + 1) % _ice.length](r, c) ? 1 : 0);
        g.ice = true;
      } else {
        g.digit = (v: digit(), count: 8 + k ~/ 2);
      }
      if (k >= 3) g.score = 900 + k * 140;
      if (k >= 5) {
        final q = _locks[k % _locks.length];
        L.locks = _grid((r, c) => q(r, c) ? 1 : 0);
        g.locks = true;
      }
      if (k >= 7) g.gems = 2;
    } else if (ch == 13) {
      // mirror: 3-5-3
      L.rule = Rule.mirror;
      L.target = 10 + k ~/ 2;
      if (k % 3 == 0) {
        g.score = 900 + k * 130;
      } else if (k % 3 == 1) {
        L.ice = _grid((r, c) => _ice[(k + 2) % _ice.length](r, c) ? 1 : 0);
        g.ice = true;
      } else {
        g.digit = (v: digit(), count: 7 + k ~/ 2);
      }
      if (k >= 4) {
        final q = _stones[k % _stones.length];
        L.stones = _grid((r, c) => q(r, c) ? 1 : 0);
        g.stones = true;
      }
      if (k >= 7) {
        g.timers = 3;
        L.timer = 8;
      }
    } else if (ch == 14) {
      // the trial: the new rules together
      L.rule = const [Rule.div, Rule.mirror, Rule.sum, Rule.alt][k % 4];
      L.target = switch (L.rule) {
        Rule.div => const [2, 3, 2][k % 3],
        Rule.mirror => 10 + k % 3,
        Rule.sum => 13 + k ~/ 3,
        _ => 5 + k % 3,
      };
      if (L.rule == Rule.sum || k % 2 == 1) L.portals = portalSets[k % portalSets.length];
      // the new rules are hard enough on their own: a small patch of ice and one-hit stones
      final easy = L.rule == Rule.div || L.rule == Rule.mirror, ip = easy ? _ice[0] : _ice[k % _ice.length];
      L.ice = _grid((r, c) => ip(r, c) ? 1 : 0);
      g.ice = true;
      if (k % 2 == 0) {
        final q = _stones[(k + 1) % _stones.length];
        L.stones = _grid((r, c) => q(r, c) ? (easy ? 1 : 2) : 0);
        g.stones = true;
      }
      if (k % 3 == 1 && L.rule == Rule.alt) {
        final q = _locks[k % _locks.length];
        L.locks = _grid((r, c) => q(r, c) ? 1 : 0);
        g.locks = true;
      }
      if (k % 3 == 2) {
        g.timers = 3;
        L.timer = 7;
      }
      if (k >= 5 && k % 2 == 1) g.gems = 2;
    } else {
      L.rule = Rule.mult;
      L.target = _multTargets[k];
      L.ice = _grid((r, c) => _ice[(k + 1) % _ice.length](r, c) ? 1 + (k >= 5 && (r * c) % 2 == 0 ? 1 : 0) : 0);
      g.ice = true;
      if (k % 2 == 1 || k >= 6) {
        final p = _stones[(k + 2) % _stones.length];
        L.stones = _grid((r, c) => p(r, c) ? (k >= 6 ? 2 : 1) : 0);
        g.stones = true;
        L.ice = _grid((r, c) => L.stones![r][c] != 0 ? 0 : L.ice![r][c]);
      }
      if (k >= 3) g.gems = 1 + k ~/ 4;
    }
    if (ch >= 11) {
      // portal cells hold no stones, and nothing sits under a stone
      final st = L.stones;
      if (st != null) {
        for (final p in L.portals ?? const <List<int>>[]) {
          st[p[0]][p[1]] = 0;
          st[p[2]][p[3]] = 0;
        }
        if (L.ice != null) L.ice = _grid((r, c) => st[r][c] != 0 ? 0 : L.ice![r][c]);
        if (L.locks != null) L.locks = _grid((r, c) => st[r][c] != 0 ? 0 : L.locks![r][c]);
      }
    }
    out.add(L);
  }
  return out;
}

final List<Level> levels = buildLevels();

// ---------- levels made by players: a short code holds the whole level ----------
// The same format as encodeLevel/decodeLevel in logic.js, so codes work in both versions.
const customLimits = {
  Rule.sum: (6, 30), Rule.prod: (4, 72), Rule.mult: (3, 12), Rule.ladder: (3, 5), Rule.alt: (1, 9), Rule.div: (1, 4), Rule.mirror: (6, 20),
};
int ruleChapter(Rule r) => levels.firstWhere((l) => l.rule == r).chapter;
const _b64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
int _checkByte(List<int> b) => (b.fold(0, (a, x) => a + x) & 255) ^ 0x5A;

String encodeLevel(Level L) {
  final g = L.goals, p = L.portals ?? const <List<int>>[];
  final bytes = [1, L.rule.index, L.target, L.moves, ((g.score ?? 0) / 100).round(), g.digit?.v ?? 0, g.digit?.count ?? 0, g.gems ?? 0, g.timers ?? 0,
    g.timers != null && g.timers! > 0 ? L.timer : 0, p.length];
  for (final q in p) {
    bytes..add(q[0] * N + q[1])..add(q[2] * N + q[3]);
  }
  int cell(int i) {
    final r = i ~/ N, c = i % N, st = L.stones?[r][c] ?? 0;
    return st > 0 ? 5 + (st > 2 ? 2 : st) : ((L.ice?[r][c] ?? 0) > 2 ? 2 : (L.ice?[r][c] ?? 0)) + ((L.locks?[r][c] ?? 0) > 0 ? 3 : 0);
  }
  for (var i = 0; i < N * N; i += 2) {
    bytes.add(cell(i) << 4 | (i + 1 < N * N ? cell(i + 1) : 0));
  }
  bytes.add(_checkByte(bytes));
  var bits = 0, acc = 0;
  final out = StringBuffer();
  for (final b in bytes) {
    acc = acc << 8 | b;
    bits += 8;
    while (bits >= 6) {
      bits -= 6;
      out.write(_b64[(acc >> bits) & 63]);
    }
    acc &= (1 << bits) - 1;
  }
  if (bits > 0) out.write(_b64[(acc << (6 - bits)) & 63]);
  return out.toString();
}

/// The level from a code (or a link with it), or null when the code is broken or asks for something the game cannot play.
Level? decodeLevel(String code) {
  final s = code.trim().replaceFirst(RegExp(r'^.*[#=]'), '');
  final bytes = <int>[];
  var bits = 0, acc = 0;
  for (final ch in s.split('')) {
    final v = _b64.indexOf(ch);
    if (v < 0) return null;
    acc = acc << 6 | v;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      bytes.add((acc >> bits) & 255);
      acc &= (1 << bits) - 1;
    }
  }
  if (bytes.length < 12 || bytes[0] != 1) return null;
  final np = bytes[10], need = 11 + np * 2 + 25 + 1;
  if (np > 3 || bytes.length != need || _checkByte(bytes.sublist(0, need - 1)) != bytes[need - 1]) return null;
  if (bytes[1] >= Rule.values.length) return null;
  final rule = Rule.values[bytes[1]];
  final (lo, hi) = customLimits[rule]!;
  final target = bytes[2], moves = bytes[3];
  if (target < lo || target > hi || moves < 5 || moves > 60) return null;
  Grid grid() => List.generate(N, (_) => List.filled(N, 0));
  final ice = grid(), stones = grid(), locks = grid();
  var anyIce = false, anyStone = false, anyLock = false;
  for (var i = 0; i < N * N; i++) {
    final v = (bytes[11 + np * 2 + (i >> 1)] >> (i.isOdd ? 0 : 4)) & 15, r = i ~/ N, c = i % N;
    if (v > 7) return null;
    if (v >= 6) {
      stones[r][c] = v - 5;
      anyStone = true;
    } else {
      ice[r][c] = v % 3;
      locks[r][c] = v >= 3 ? 1 : 0;
      anyIce |= v % 3 > 0;
      anyLock |= v >= 3;
    }
  }
  final portals = <List<int>>[];
  for (var k = 0; k < np; k++) {
    final a = bytes[11 + k * 2], b = bytes[12 + k * 2];
    if (a >= N * N || b >= N * N || a == b) return null;
    portals.add([a ~/ N, a % N, b ~/ N, b % N]);
  }
  final L = Level(0, ruleChapter(rule), 0, moves)
    ..rule = rule
    ..target = target
    ..custom = true;
  final g = L.goals;
  if (bytes[4] > 0) g.score = bytes[4] * 100;
  if (bytes[5] > 0) {
    if (bytes[5] > 9 || bytes[6] == 0) return null;
    g.digit = (v: bytes[5], count: bytes[6]);
  }
  g.ice = anyIce;
  g.stones = anyStone;
  g.locks = anyLock;
  if (bytes[7] > 0) g.gems = bytes[7] > 9 ? 9 : bytes[7];
  if (bytes[8] > 0) {
    if (bytes[9] < 3 || bytes[9] > 20) return null;
    g.timers = bytes[8] > 9 ? 9 : bytes[8];
    L.timer = bytes[9];
  }
  if (g.score == null && g.digit == null && !anyIce && !anyStone && !anyLock && g.gems == null && g.timers == null) return null;
  L.ice = anyIce ? ice : null;
  L.stones = anyStone ? stones : null;
  L.locks = anyLock ? locks : null;
  L.portals = np > 0 ? portals : null;
  return L;
}

/// Everyone who opens a code gets the same first board.
int codeSeed(String code) {
  var h = 2166136261;
  for (final u in code.codeUnits) {
    h = _imul(h ^ u, 16777619);
  }
  return h & 0x3fffffff;
}

// ---------- one game of one level ----------
enum Kind { num, stone, gem }

class Tile {
  final int id;
  final Kind t;
  int v = 0, hp = 0, timer = 0, from = 0;
  bool x2 = false, bomb = false, lock = false;
  Tile(this.id, this.t);
  Tile copy() => Tile(id, t)
    ..v = v
    ..hp = hp
    ..timer = timer
    ..from = from
    ..x2 = x2
    ..bomb = bomb
    ..lock = lock;
}

// everything a move can change, including the random numbers: undo puts it back
class Snapshot {
  final int rand, nextId, moves, score, digits, gems, defused, chains, target;
  final bool boom;
  final Grid ice;
  final List<List<Tile?>> board;
  final Map<int, int> stuck;
  Snapshot(this.rand, this.nextId, this.moves, this.score, this.digits, this.gems, this.defused, this.chains, this.target, this.boom, this.ice, this.board, this.stuck);
}

class P {
  final int r, c;
  const P(this.r, this.c);
  @override
  bool operator ==(Object other) => other is P && other.r == r && other.c == c;
  @override
  int get hashCode => r * N + c;
}

enum GoalKind { score, digit, ice, stones, gems, locks, timers }

class GoalState {
  final GoalKind kind;
  final int have, need, left, v;
  final bool done;
  const GoalState(this.kind, {this.have = 0, this.need = 0, this.left = -1, this.v = 0, required this.done});
  bool get counts => left >= 0; // "left" goals count down to zero
}

class PlayEvent {
  int n = 0, gained = 0, defused = 0, boomAt = -1;
  bool x2 = false, shuffled = false, boom = false;
  P? bomb;
  int? target;
  final blasts = <P>[], unlocked = <P>[];
  List<P> rescued = [];
}

const _weights = {
  Rule.sum: [0, 14, 14, 13, 12, 11, 10, 9, 9, 8],
  Rule.prod: [0, 8, 15, 15, 13, 9, 12, 6, 9, 8],
  Rule.mult: [0, 12, 12, 12, 12, 11, 11, 10, 10, 10],
  Rule.ladder: [0, 10, 11, 12, 12, 12, 12, 12, 11, 10],
  Rule.alt: [0, 12, 12, 12, 11, 11, 11, 11, 10, 9],
  Rule.div: [0, 3, 14, 12, 12, 5, 12, 3, 12, 10],
  Rule.mirror: [0, 14, 14, 13, 12, 11, 10, 9, 9, 8],
};
// can this digit be part of a division chain that gives t? (as the first digit, or dividing one)
bool _divUseful(int v, int t) => v % t == 0 || [for (var f = 1; f <= 9; f++) f].any((f) => f % t == 0 && (f ~/ t) % v == 0);
bool _free(Tile? t) => t != null && t.t == Kind.num && !t.lock;
int _key(int r, int c) => r * N + c;
bool _near8(P a, P b) => (a.r - b.r).abs() <= 1 && (a.c - b.c).abs() <= 1 && (a.r != b.r || a.c != b.c);

class Game {
  final Level L;
  final Rng rand;
  int nextId = 1, moves, score = 0, digits = 0, gems = 0, defused = 0, chains = 0;
  bool boom = false;
  late Grid ice;
  late List<List<Tile?>> board;
  bool _built = false;
  final _stuck = <int, int>{};
  final link = <int, P>{}; // portal cell → its pair

  Game(this.L, [int? seed])
      : rand = rng(seed ?? DateTime.now().microsecondsSinceEpoch & 0x3fffffff),
        moves = L.moves {
    for (final p in L.portals ?? const <List<int>>[]) {
      link[_key(p[0], p[1])] = P(p[2], p[3]);
      link[_key(p[2], p[3])] = P(p[0], p[1]);
    }
    ice = _grid((r, c) => L.ice?[r][c] ?? 0);
    board = List.generate(N, (r) => List.generate(N, (c) {
          final hp = L.stones?[r][c] ?? 0;
          if (hp > 0) return _make(Kind.stone)..hp = hp;
          final t = num();
          if ((L.locks?[r][c] ?? 0) != 0) t.lock = true;
          return t;
        }));
    _built = true;
    if (L.goals.timers != null) {
      final r = 1 + (rand() * 3).floor(), c = 1 + (rand() * 5).floor(), t = board[r][c];
      if (_free(t)) {
        t!.timer = L.timer;
        t.x2 = false;
      }
    }
    if (L.goals.gems != null) {
      for (var i = 0; i < (L.goals.gems! < 2 ? L.goals.gems! : 2); i++) {
        for (var tries = 0; tries < 20; tries++) {
          final r = (rand() * 2).floor(), c = (rand() * N).floor();
          if (board[r][c]!.t == Kind.num) {
            board[r][c] = _make(Kind.gem);
            break;
          }
        }
      }
    }
    ensureMove();
  }

  Tile _make(Kind k) => Tile(nextId++, k);
  Iterable<Tile> get tiles sync* {
    for (final row in board) {
      for (final t in row) {
        if (t != null) yield t;
      }
    }
  }

  Tile num() {
    var w = _weights[L.rule]!.map((x) => x.toDouble()).toList();
    if (L.rule == Rule.prod) w = [for (var v = 0; v < 10; v++) v > 0 && L.target % v != 0 ? w[v] * .15 : w[v]];
    if (L.rule == Rule.div) w = [for (var v = 0; v < 10; v++) v > 0 && _divUseful(v, L.target) ? w[v] : w[v] * .15];
    if (_built) {
      final have = List.filled(10, 0);
      var all = 0;
      for (final t in tiles) {
        if (t.t == Kind.num) {
          have[t.v]++;
          all++;
        }
      }
      final base = w.reduce((a, b) => a + b);
      w = [for (var v = 0; v < 10; v++) w[v] != 0 ? w[v] / (0.5 + have[v] / (all * w[v] / base < 1 ? 1 : all * w[v] / base)) : 0];
    }
    final total = w.reduce((a, b) => a + b);
    var x = rand() * total;
    var v = 1;
    for (; v <= 9; v++) {
      x -= w[v];
      if (x < 0) break;
    }
    return _make(Kind.num)
      ..v = v > 9 ? 9 : v
      ..x2 = rand() < .035;
  }

  Tile spawn() {
    final tm = L.goals.timers;
    if (tm != null) {
      final onBoard = tiles.where((t) => t.timer > 0).length;
      if (onBoard < 2 && onBoard + defused < tm && rand() < .13) {
        return num()
          ..timer = L.timer
          ..x2 = false;
      }
    }
    final g = L.goals.gems;
    if (g != null) {
      final onBoard = tiles.where((t) => t.t == Kind.gem).length;
      if (onBoard < 2 && onBoard + gems < g && rand() < .18) return _make(Kind.gem);
    }
    return num();
  }

  // ---------- goals ----------
  int iceLeft() => ice.expand((r) => r).where((x) => x > 0).length;
  int stonesLeft() => tiles.where((t) => t.t == Kind.stone).length;
  int locksLeft() => tiles.where((t) => t.lock).length;

  List<GoalState> goals() {
    final g = L.goals, list = <GoalState>[];
    GoalState have(GoalKind k, int h, int n, [int v = 0]) => GoalState(k, have: h, need: n, v: v, done: h >= n);
    GoalState left(GoalKind k, int l) => GoalState(k, left: l, done: l == 0);
    if (g.score != null) list.add(have(GoalKind.score, score, g.score!));
    if (g.digit != null) list.add(have(GoalKind.digit, digits, g.digit!.count, g.digit!.v));
    if (g.ice) list.add(left(GoalKind.ice, iceLeft()));
    if (g.stones) list.add(left(GoalKind.stones, stonesLeft()));
    if (g.gems != null) list.add(have(GoalKind.gems, gems, g.gems!));
    if (g.locks) list.add(left(GoalKind.locks, locksLeft()));
    if (g.timers != null) list.add(have(GoalKind.timers, defused, g.timers!));
    return list;
  }

  bool won() => !L.marathon && goals().every((g) => g.done); // marathon and endless have no goals
  bool lost() => !won() && (moves <= 0 || boom);
  int stars() {
    final part = moves / L.moves;
    return part >= .3 ? 3 : part >= .12 ? 2 : 1;
  }

  // ---------- checking a chain ----------
  bool ruleOk(List<int> vals) {
    final t = L.target;
    if (vals.length < minLen(L)) return false;
    switch (L.rule) {
      case Rule.ladder:
        final d = vals[1] - vals[0];
        if (d.abs() != 1) return false;
        for (var i = 1; i < vals.length; i++) {
          if (vals[i] - vals[i - 1] != d) return false;
        }
        return true;
      case Rule.sum:
        return vals.fold(0, (a, b) => a + b) == t;
      case Rule.prod:
        return vals.fold(1, (a, b) => a * b) == t;
      case Rule.mult:
        return vals.fold(0, (a, b) => a + b) % t == 0;
      case Rule.alt:
        return altSum(vals) == t;
      case Rule.div:
        return divOf(vals) == t;
      case Rule.mirror:
        return isMirror(vals) && vals.fold(0, (a, b) => a + b) == t;
    }
  }

  // two cells a chain can step between: next to each other, or the two cells of a portal
  bool linked(P a, P b) => _near8(a, b) || link[_key(a.r, a.c)] == b;

  bool valid(List<P> path) {
    final seen = <int>{};
    for (var i = 0; i < path.length; i++) {
      final p = path[i];
      if (p.r < 0 || p.c < 0 || p.r >= N || p.c >= N) return false;
      if (!_free(board[p.r][p.c]) || seen.contains(_key(p.r, p.c))) return false;
      if (i > 0 && !linked(path[i - 1], p)) return false;
      seen.add(_key(p.r, p.c));
    }
    return ruleOk([for (final p in path) board[p.r][p.c]!.v]);
  }

  int running(List<P> path) {
    final vals = [for (final p in path) board[p.r][p.c]!.v];
    if (L.rule == Rule.ladder) return vals.length;
    if (L.rule == Rule.alt) return altSum(vals);
    if (L.rule == Rule.div) return divOf(vals) ?? -1; // -1: a step left a remainder
    return L.rule == Rule.prod ? vals.fold(1, (a, b) => a * b) : vals.fold(0, (a, b) => a + b);
  }

  // all (or up to `limit`) valid chains of up to maxLen tiles; `from` keeps only chains that start in that cell
  List<List<P>> paths({int limit = 1, int maxLen = 7, int perStart = 1 << 30, P? from}) {
    final out = <List<P>>[], seen = <int>{}, t = L.target, rule = L.rule, min = minLen(L);
    if ((rule == Rule.mult || rule == Rule.alt) && maxLen > 5) maxLen = 5;
    var mine = 0;
    bool full() => out.length >= limit || mine >= perStart;
    void dfs(int r, int c, List<P> acc, int agg) {
      if (full()) return;
      if (acc.length >= min) {
        final ok = switch (rule) {
          Rule.ladder => true,
          Rule.mirror => agg == t && isMirror([for (final p in acc) board[p.r][p.c]!.v]),
          Rule.mult => agg % t == 0,
          _ => agg == t,
        };
        if (ok) {
          out.add(List.of(acc));
          mine++;
        }
      }
      if (acc.length >= maxLen) return;
      if ((rule == Rule.sum || rule == Rule.mirror) && agg >= t) return;
      if (rule == Rule.prod && (agg > t || t % agg != 0)) return;
      if (rule == Rule.div && agg < t) return; // dividing never makes the number bigger
      void step(int nr, int nc) {
        final tile = board[nr][nc], k = _key(nr, nc);
        if (!_free(tile) || seen.contains(k)) return;
        if (rule == Rule.div && agg % tile!.v != 0) return;
        if (rule == Rule.ladder) {
          final d = tile!.v - agg;
          if (d.abs() != 1) return;
          if (acc.length >= 2) {
            final a = board[acc[0].r][acc[0].c]!.v, b = board[acc[1].r][acc[1].c]!.v;
            if (d != b - a) return;
          }
        }
        seen.add(k);
        acc.add(P(nr, nc));
        dfs(nr, nc, acc, rule == Rule.prod ? agg * tile!.v : rule == Rule.div ? agg ~/ tile!.v : rule == Rule.ladder ? tile!.v : rule == Rule.alt && acc.length.isEven ? agg - tile!.v : agg + tile!.v);
        acc.removeLast();
        seen.remove(k);
      }

      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          final nr = r + dr, nc = c + dc;
          if ((dr == 0 && dc == 0) || nr < 0 || nc < 0 || nr >= N || nc >= N) continue;
          step(nr, nc);
          if (full()) return;
        }
      }
      final far = link[_key(r, c)];
      if (far != null) step(far.r, far.c);
    }

    for (var r = 0; r < N; r++) {
      for (var c = 0; c < N; c++) {
        final tile = board[r][c];
        if (!_free(tile) || (from != null && (from.r != r || from.c != c))) continue;
        seen.add(_key(r, c));
        mine = 0;
        dfs(r, c, [P(r, c)], tile!.v);
        seen.remove(_key(r, c));
        if (out.length >= limit) return out;
      }
    }
    return out;
  }

  void _reroll() {
    for (final t in tiles) {
      if (t.t == Kind.num) {
        t.v = num().v;
        nextId--;
      }
    }
  }

  bool ensureMove() {
    var n = 0;
    while (paths().isEmpty && n++ < 200) {
      _reroll();
    }
    return n > 0;
  }

  List<P> goalCells() {
    final out = <P>[];
    for (var r = 0; r < N; r++) {
      for (var c = 0; c < N; c++) {
        final t = board[r][c];
        if (!_free(t)) continue;
        if (ice[r][c] > 0 || (r > 0 && board[r - 1][c]?.t == Kind.gem) || t!.timer > 0) out.add(P(r, c));
      }
    }
    return out;
  }

  // a goal cell that has been stuck for two moves in a row gets a digit that fits
  List<P> rescue() {
    final fixed = <P>[];
    final cells = goalCells(), now = {for (final p in cells) _key(p.r, p.c)};
    _stuck.removeWhere((k, _) => !now.contains(k));
    for (final p in cells) {
      final k = _key(p.r, p.c), tile = board[p.r][p.c]!;
      if (paths(from: p).isNotEmpty) {
        _stuck.remove(k);
        continue;
      }
      final n = (_stuck[k] ?? 0) + 1;
      _stuck[k] = n;
      if (n < 2) continue;
      final old = tile.v, order = _v8Shuffle([1, 2, 3, 4, 5, 6, 7, 8, 9], rand.call);
      for (final v in order) {
        tile.v = v;
        if (paths(from: p).isNotEmpty) break;
      }
      if (paths(from: p).isEmpty) {
        tile.v = old;
      } else {
        _stuck.remove(k);
        if (tile.v != old) fixed.add(p);
      }
    }
    return fixed;
  }

  // ---------- playing a chain ----------
  PlayEvent? play(List<P> path) {
    if (!valid(path) || moves <= 0 || won()) return null;
    final ev = PlayEvent()..n = path.length;
    final kill = <int, P>{for (final p in path) _key(p.r, p.c): p};
    final queue = [for (final p in path) if (board[p.r][p.c]!.bomb) p];
    final blasted = <int>{};
    while (queue.isNotEmpty) {
      final b = queue.removeAt(0);
      if (!blasted.add(_key(b.r, b.c))) continue;
      ev.blasts.add(b);
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          final r = b.r + dr, c = b.c + dc;
          if (r < 0 || c < 0 || r >= N || c >= N) continue;
          final tile = board[r][c];
          if (tile == null) continue;
          if (tile.t == Kind.num) {
            kill[_key(r, c)] = P(r, c);
            if (tile.bomb) queue.add(P(r, c));
          }
          if (tile.t == Kind.stone) tile.hp = 0;
        }
      }
    }
    final hit = <int>{};
    for (final p in kill.values) {
      for (final (dr, dc) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final r = p.r + dr, c = p.c + dc;
        if (r < 0 || c < 0 || r >= N || c >= N) continue;
        final tile = board[r][c];
        if (tile?.t == Kind.stone && hit.add(tile!.id)) tile.hp -= 1;
        if (tile != null && tile.lock && !kill.containsKey(_key(r, c))) {
          tile.lock = false;
          ev.unlocked.add(P(r, c));
        }
      }
    }
    final x2 = path.any((p) => board[p.r][p.c]!.x2);
    var gained = path.length * path.length * 10 + (kill.length - path.length) * 15;
    if (x2) gained *= 2;
    score += gained;
    ev
      ..gained = gained
      ..x2 = x2;
    for (final p in kill.values) {
      final tile = board[p.r][p.c]!;
      if (tile.timer > 0) {
        defused++;
        ev.defused++;
      }
      if (L.goals.digit != null && tile.v == L.goals.digit!.v) digits++;
      if (ice[p.r][p.c] > 0) ice[p.r][p.c]--;
      board[p.r][p.c] = null;
    }
    for (var r = 0; r < N; r++) {
      for (var c = 0; c < N; c++) {
        final t = board[r][c];
        if (t?.t == Kind.stone && t!.hp <= 0) board[r][c] = null;
      }
    }
    final bombLen = L.rule == Rule.prod || L.rule == Rule.div ? 4 : 5;
    if (path.length >= bombLen) {
      final last = path.last, b = num();
      b
        ..bomb = true
        ..x2 = false;
      board[last.r][last.c] = b;
      ev.bomb = last;
    }
    _tick(ev);
    fall();
    if (!L.endless) moves--;
    chains++;
    if (L.marathon) {
      // a new target after every chain; in endless mode it grows every 10 chains
      L.target = 10 + (rand() * 7).floor() + (L.endless ? stage() - 1 : 0);
      ev.target = L.target;
    }
    if (!won() && boom) ev.boom = true;
    if (!won() && !boom && moves > 0) {
      ev.rescued = rescue();
      ev.shuffled = ensureMove();
    }
    return ev;
  }

  int stage() => 1 + (chains ~/ 10).clamp(0, 12); // endless mode: 1, 2, 3 …

  Snapshot snapshot() => Snapshot(rand.s, nextId, moves, score, digits, gems, defused, chains, L.target, boom, [for (final row in ice) List.of(row)],
      [for (final row in board) [for (final t in row) t?.copy()]], Map.of(_stuck));

  void restore(Snapshot x) {
    rand.s = x.rand;
    nextId = x.nextId;
    moves = x.moves;
    score = x.score;
    digits = x.digits;
    gems = x.gems;
    defused = x.defused;
    chains = x.chains;
    boom = x.boom;
    L.target = x.target;
    ice = [for (final row in x.ice) List.of(row)];
    board = [for (final row in x.board) [for (final t in row) t?.copy()]];
    _stuck
      ..clear()
      ..addAll(x.stuck);
  }

  void _tick(PlayEvent ev) {
    for (final t in tiles.toList()) {
      if (t.timer <= 0) continue;
      t.timer--;
      if (t.timer <= 0 && !won()) {
        boom = true;
        ev.boomAt = t.id;
      }
    }
  }

  // ---------- boosters: they do not cost a move ----------
  bool hammer(int r, int c) {
    final tile = board[r][c];
    if (tile == null || tile.t == Kind.gem || won() || lost()) return false;
    if (tile.t == Kind.num) {
      if (L.goals.digit != null && tile.v == L.goals.digit!.v) digits++;
      if (tile.timer > 0) defused++;
      if (ice[r][c] > 0) ice[r][c]--;
    }
    board[r][c] = null;
    fall();
    if (!won()) ensureMove();
    return true;
  }

  bool shuffle() {
    if (won() || lost()) return false;
    _reroll();
    ensureMove();
    return true;
  }

  // tiles fall inside each stretch of a column between stones; new tiles fill the gaps from above
  void fall() {
    for (;;) {
      for (var c = 0; c < N; c++) {
        var bottom = N - 1;
        while (bottom >= 0) {
          var top = bottom;
          while (top >= 0 && board[top][c]?.t != Kind.stone) {
            top--;
          }
          final movable = <Tile>[];
          for (var r = bottom; r > top; r--) {
            if (board[r][c] != null) movable.add(board[r][c]!);
          }
          var r = bottom;
          for (final t in movable) {
            board[r--][c] = t;
          }
          var born = 0;
          for (; r > top; r--) {
            board[r][c] = spawn()..from = ++born;
          }
          bottom = top - 1;
        }
      }
      var got = 0;
      for (var r = 0; r < N; r++) {
        for (var c = 0; c < N; c++) {
          if (board[r][c]?.t == Kind.gem && (r == N - 1 || board[r + 1][c]?.t == Kind.stone)) {
            board[r][c] = null;
            gems++;
            got++;
          }
        }
      }
      if (got == 0) break;
    }
  }
}

// logic.js shuffles with `order.sort(() => rand() - .5)`. The result depends on the sorting algorithm,
// so this repeats what V8 does for short arrays (TimSort: one run, then binary insertion), call for call.
List<int> _v8Shuffle(List<int> a, double Function() rand) {
  double cmp() => rand() - .5;
  final n = a.length;
  if (n < 2) return a;
  var run = 2;
  final desc = cmp() < 0;
  for (var i = 2; i < n; i++) {
    final o = cmp();
    if (desc ? o >= 0 : o < 0) break;
    run++;
  }
  if (desc) {
    for (var i = 0, j = run - 1; i < j; i++, j--) {
      final x = a[i];
      a[i] = a[j];
      a[j] = x;
    }
  }
  for (var start = run; start < n; start++) {
    var left = 0, right = start;
    final pivot = a[start];
    while (left < right) {
      final mid = left + ((right - left) >> 1);
      if (cmp() < 0) {
        right = mid;
      } else {
        left = mid + 1;
      }
    }
    for (var p = start; p > left; p--) {
      a[p] = a[p - 1];
    }
    a[left] = pivot;
  }
  return a;
}

// ---------- the hint bot: from many valid chains it picks the one that helps this level's goals most ----------
double chainValue(Game g, List<P> path) {
  final goals = g.L.goals, inPath = {for (final p in path) p.r * N + p.c};
  final iceW = goals.ice && g.iceLeft() <= 3 ? 20 : 6;
  double v = path.length.toDouble();
  if (goals.score != null) v += path.length * path.length / 3;
  for (final p in path) {
    final t = g.board[p.r][p.c]!;
    if (goals.ice && g.ice[p.r][p.c] > 0) v += iceW;
    if (goals.digit != null && t.v == goals.digit!.v) v += 3;
    if (t.bomb) v += 7;
    if (t.x2) v += 2;
    if (t.timer > 0) v += 12 + (10 - t.timer) * 4;
    if (goals.ice) {
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          final r = p.r + dr, c = p.c + dc;
          if ((dr != 0 || dc != 0) && r >= 0 && c >= 0 && r < N && c < N && g.ice[r][c] > 0 && !inPath.contains(r * N + c)) v += 1;
        }
      }
    }
    if (goals.gems != null) {
      for (var r = p.r - 1; r >= 0; r--) {
        final above = g.board[r][p.c];
        if (above?.t == Kind.stone) break;
        if (above?.t == Kind.gem) {
          v += 6 + r * r;
          break;
        }
      }
    }
  }
  if (goals.locks) {
    final near = <int>{};
    for (final p in path) {
      for (final (dr, dc) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final r = p.r + dr, c = p.c + dc;
        if (r >= 0 && c >= 0 && r < N && c < N && (g.board[r][c]?.lock ?? false)) near.add(r * N + c);
      }
    }
    v += near.length * (g.locksLeft() <= 3 ? 14 : 7);
  }
  if (goals.stones) {
    final near = <int>{};
    for (final p in path) {
      for (final (dr, dc) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final r = p.r + dr, c = p.c + dc;
        if (r < 0 || c < 0 || r >= N || c >= N) continue;
        final t = g.board[r][c];
        if (t?.t == Kind.stone && !inPath.contains(r * N + c)) near.add(t!.id);
      }
    }
    v += near.length * 5;
  }
  return v;
}

List<P>? bestChain(Game g) {
  List<P>? b;
  var bv = -1.0;
  for (final p in g.paths(limit: 400, maxLen: 7, perStart: 8)) {
    final v = chainValue(g, p);
    if (v > bv) {
      bv = v;
      b = p;
    }
  }
  return b;
}

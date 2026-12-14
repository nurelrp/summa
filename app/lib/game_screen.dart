// The game screen: board drawing and animation, drawing chains with a finger, effects, boosters and the end cards.
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'logic.dart';
import 'progress.dart';
import 'save.dart';
import 'sound.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';
import 'cards.dart';

enum Mode { level, marathon, daily, endless, custom } // custom: a level from the constructor, opened by its code

class GameScreen extends StatefulWidget {
  final Mode mode;
  final int n; // level number for Mode.level
  final String code; // the level code for Mode.custom
  const GameScreen({super.key, this.mode = Mode.level, this.n = 1, this.code = ''});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _Ghost {
  final Tile t;
  final int r, c;
  final bool gem;
  _Ghost(this.t, this.r, this.c, this.gem);
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  late Level level;
  late Game game;
  late int seed; // known, so a shared result can link to the very same board
  late Mode mode = widget.mode;
  int hints = 3, hammers = 1, shuffles = 1, undos = 1, hintsUsed = 0;
  bool paid = false; // coins for marathon and endless are given once a game
  bool busy = false, hammerMode = false, fresh = true, helped = false;
  Snapshot? undoSnap; // the state before the last chain
  List<P> sel = [], hint = [], tut = [];
  final rows = <int, int>{}; // tile id → row at the last frame, so falling tiles know where they come from
  final starts = <int, double>{}; // new tiles: the row they start falling from
  final flips = <int, int>{};
  final ghosts = <int, _Ghost>{};
  final fx = <Widget>[];
  int fxId = 0, gen = 0, endlessStart = 0;
  bool recordShown = false;
  Timer? hintTimer, tutTimer;
  late final quake = AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
  late final shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  double cell = 50;
  bool warnedLock = false;

  ChapterTheme get th => themeOf(level.chapter);
  bool get endless => mode == Mode.endless;
  bool get freePlay => mode == Mode.marathon || endless; // no undo, the target changes every chain
  bool get tutorialOn => mode == Mode.level && level.n == 1 && !save.tutorial;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  @override
  void dispose() {
    quake.dispose();
    shake.dispose();
    hintTimer?.cancel();
    tutTimer?.cancel();
    super.dispose();
  }

  void _begin() {
    seed = mode == Mode.daily ? dayNum() : mode == Mode.custom ? codeSeed(widget.code) : 1 + math.Random().nextInt(0x3fffffff);
    switch (mode) {
      case Mode.level:
        level = levels[widget.n - 1];
      case Mode.daily:
        level = dailyLevel();
      case Mode.custom:
        level = decodeLevel(widget.code) ?? levels[0];
      case Mode.marathon:
        level = Level(0, 0, 0, 30)..marathon = true;
        level.target = 12;
      case Mode.endless:
        level = Level(0, 0, 0, 30)
          ..marathon = true
          ..endless = true;
        level.target = 12;
    }
    game = Game(level, seed);
    gen++;
    paid = false;
    if (mode == Mode.level || mode == Mode.daily) {
      save.addStat('played', 1);
      save.store();
    }
    hints = 3;
    hammers = 1;
    shuffles = 1;
    undos = 1;
    undoSnap = null;
    hintsUsed = 0;
    helped = false;
    busy = false;
    hammerMode = false;
    sel = [];
    hint = [];
    tut = [];
    tutTimer?.cancel();
    endlessStart = save.endless;
    recordShown = false;
    rows.clear();
    starts.clear();
    ghosts.clear();
    fx.clear();
    fresh = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      fresh = false;
      _intro();
    });
  }

  void _restart() {
    setState(_begin);
  }

  // ---------- cards ----------
  void _intro() {
    if (!mounted) return;
    if (freePlay) {
      showCard(context, th, endless ? endlessIntro(th) : marathonIntro(th));
      return;
    }
    final custom = mode == Mode.custom, first = !custom && !save.seen.contains(level.chapter);
    showCard(context, th, introCard(context, th, level, game, chapterIntro: first, daily: mode == Mode.daily, custom: custom)).then((_) {
      if (!custom) save.seen.add(level.chapter);
      save.store();
      _showTutorial();
    });
  }

  Future<void> _settings() async {
    final a = await showCard(context, th, SettingsCard(level.chapter));
    if (a == 'rules' && mounted) await showCard(context, th, rulesCard(context, th, level.chapter));
    if (mounted) setState(() {});
  }

  void _report(Reporter r) {
    r.check();
    save.store();
    showToasts(r);
  }

  void _win() {
    sfx.win();
    Sfx.buzz(3);
    final s = game.stars();
    if (mode == Mode.custom) {
      // a player's level gives no stars, coins or league points
      showCard(context, th, customWinCard(context, th, game, share: shareCustom(widget.code, s, game.score)), confetti: true).then((a) {
        if (!mounted) return;
        if (a == 'again') _restart();
        if (a == 'edit' || a == 'menu') Navigator.of(context).pop(a);
      });
      return;
    }
    if (mode == Mode.daily) {
      final d = today(), got = save.daily.containsKey(d) ? 1 : 15;
      save.daily[d] = math.max(save.daily[d] ?? 0, s);
      save.earn(got);
      save.leaguePts(30);
      _report(Reporter()..dailyWin());
      showCard(context, th, dailyWinCard(context, th, game, share: shareDaily(level.n, s, game.score, seed, save.liveStreak), coins: got), confetti: true);
      return;
    }
    final n = level.n, first = save.starsOf(n) == 0;
    final gain = (first ? 5 : 0) + 5 * math.max<int>(0, s - save.starsOf(n)), got = gain > 0 ? gain : 1; // new stars pay, a replay gives a coin
    save.earn(got);
    save.leaguePts(10 + 5 * s);
    save.stars['$n'] = math.max(save.starsOf(n), s);
    save.best['$n'] = math.max(save.best['$n'] ?? 0, game.score);
    _report(Reporter()..levelWin(stars: s, noHints: hintsUsed == 0, noHelp: !helped, chapter: level.chapter));
    showCard(context, th, winCard(context, th, level, game, chapterDone: level.k == 9 && first, share: shareLevel(n, s, game.score, seed), coins: got), confetti: true).then((action) {
      if (!mounted) return;
      if (action == 'next') Navigator.of(context).pushReplacement(fadeRoute(GameScreen(n: n + 1)));
      if (action == 'again') _restart();
      if (action == 'map') Navigator.of(context).pop();
    });
  }

  void _lose() {
    if (mode == Mode.marathon) {
      final rec = game.score > save.marathon, old = save.marathon;
      if (rec) {
        save.marathon = game.score;
        sfx.win();
        Sfx.buzz(3);
      } else {
        sfx.lose();
        Sfx.buzz(4);
      }
      final got = paid ? 0 : game.score ~/ 500;
      if (!paid) save.leaguePts(game.score ~/ 100);
      paid = true;
      if (got > 0) save.earn(got);
      _report(Reporter()..marathonEnd());
      showCard(context, th, marathonEnd(context, th, game.score, rec ? old : save.marathon, rec, coins: got), confetti: rec).then((a) {
        if (!mounted) return;
        if (a == 'again') _restart();
        if (a == 'menu') Navigator.of(context).pop();
      });
      return;
    }
    sfx.lose();
    Sfx.buzz(4);
    showCard(context, th, loseCard(context, th, level, game)).then((a) {
      if (!mounted) return;
      if (a == 'again') _restart();
      if (a == 'map') Navigator.of(context).pop(mode == Mode.custom ? 'edit' : null);
    });
  }

  // ---------- the tutorial hand on level 1 ----------
  void _showTutorial() {
    if (!mounted || !tutorialOn || !_canPlay() || sel.isNotEmpty) return;
    setState(() => tut = bestChain(game) ?? []);
  }

  void _hideTutorial() {
    tutTimer?.cancel();
    if (tut.isNotEmpty) setState(() => tut = []);
  }

  // the hand comes back after 4 s without touching the board
  void _idleTutorial() {
    tutTimer?.cancel();
    if (tutorialOn) tutTimer = Timer(const Duration(seconds: 4), _showTutorial);
  }

  // ---------- input ----------
  P? _cellAt(Offset o, {bool loose = false}) {
    final x = o.dx / cell, y = o.dy / cell;
    final c = x.floor(), r = y.floor();
    if (r < 0 || c < 0 || r >= N || c >= N) return null;
    if (!loose) {
      final dx = x - c - .5, dy = y - r - .5;
      if (dx * dx + dy * dy > .42 * .42) return null; // only near the centre, so diagonals are easy to draw
    }
    return P(r, c);
  }

  bool _canPlay() => !busy && !game.won() && !game.lost();

  void _down(Offset o) {
    _hideTutorial();
    if (!_canPlay()) return;
    _clearHint();
    if (hammerMode) return _useHammer(o);
    final p = _cellAt(o);
    sel = [];
    if (p != null) _pick(p);
    setState(() {});
  }

  void _move(Offset o) {
    if (sel.isEmpty || busy) return;
    final p = _cellAt(o);
    if (p != null) _pick(p);
  }

  void _up() {
    _idleTutorial();
    if (sel.isEmpty) return;
    if (sel.length < 2) {
      setState(() => sel = []);
      return;
    }
    _submit(List.of(sel));
  }

  void _pick(P p) {
    final t = game.board[p.r][p.c];
    if (t == null || t.t != Kind.num) return;
    if (t.lock) {
      if (!warnedLock) {
        toast(tr('Плитка под замком — откройте её цепочкой рядом', 'This tile is locked — open it with a chain next to it', 'Плитка кулпуда — жанынан чынжыр өткөрүп ачыңыз'));
        warnedLock = true;
      }
      return;
    }
    final i = sel.indexOf(p);
    if (i >= 0 && i == sel.length - 2) {
      setState(() => sel.removeLast());
      sfx.pick(sel.length);
      return;
    }
    if (i >= 0) return;
    if (sel.isNotEmpty && !game.linked(sel.last, p)) return;
    setState(() => sel.add(p));
    sfx.pick(sel.length);
    Sfx.buzz(0);
  }

  int _iceTotal() => game.ice.expand((r) => r).fold(0, (a, b) => a + b);

  // ---------- playing a chain ----------
  void _submit(List<P> path) {
    if (!game.valid(path)) {
      sfx.bad();
      Sfx.buzz(0);
      shake.forward(from: 0);
      final min = minLen(level);
      if (path.length < min) {
        toast(tr('Нужно минимум $min плитки', 'At least $min tiles needed', 'Жок дегенде $min плитка керек'));
      } else {
        final v = game.running(path), t = level.target;
        toast(switch (level.rule) {
          Rule.ladder => tr('Цифры должны идти подряд: 3-4-5 или 7-6-5', 'Digits must go in a row: 3-4-5 or 7-6-5', 'Цифралар катары менен болушу керек: 3-4-5 же 7-6-5'),
          Rule.sum => tr('Сумма $v, а нужно $t', 'The sum is $v, the target is $t', 'Сумма $v, ал эми $t керек'),
          Rule.prod => tr('Произведение $v, а нужно $t', 'The product is $v, the target is $t', 'Көбөйтүндү $v, ал эми $t керек'),
          Rule.mult => tr('$v не делится на $t', '$v does not divide by $t', '$v саны $t санына бөлүнбөйт'),
          Rule.alt => tr('Плюс-минус: получилось $v, а нужно $t', 'Plus-minus: got $v, need $t', 'Плюс-минус: $v чыкты, ал эми $t керек'),
          Rule.div => v < 0
              ? tr('Делится с остатком — начните с большой цифры', 'There is a remainder — start from a big digit', 'Калдык менен бөлүнөт — чоң цифрадан баштаңыз')
              : tr('Получилось $v, а нужно $t', 'Got $v, need $t', '$v чыкты, ал эми $t керек'),
          Rule.mirror => isMirror([for (final p in path) game.board[p.r][p.c]!.v])
              ? tr('Сумма $v, а нужно $t', 'The sum is $v, the target is $t', 'Сумма $v, ал эми $t керек')
              : tr('Цепочка должна читаться одинаково с обеих сторон: 3-5-3', 'The chain must read the same from both ends: 3-5-3', 'Чынжыр эки жагынан бирдей окулушу керек: 3-5-3'),
        });
      }
      setState(() => sel = []);
      return;
    }
    if (!freePlay) undoSnap = game.snapshot();
    final before = _snapshot();
    final gemsBefore = game.gems, iceBefore = _iceTotal();
    final last = path.last;
    final colors = [for (final p in path) digitColors[game.board[p.r][p.c]!.v]!.$1];
    final ev = game.play(path)!;
    busy = true;
    sel = [];
    if (tutorialOn) {
      // the first real move ends the tutorial for good
      save.tutorial = true;
      _hideTutorial();
    }
    for (var i = 0; i < path.length; i++) {
      _shards(path[i], colors[i], 6);
    }
    sfx.ok(ev.n);
    _float('+${ev.gained}${ev.x2 ? ' ×2' : ''}', last);
    for (final b in ev.blasts) {
      _blast(b);
    }
    if (ev.blasts.isNotEmpty) {
      sfx.boom();
      Sfx.buzz(2);
      quake.forward(from: 0);
      for (final b in ev.blasts) {
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            _shards(P(b.r + dr, b.c + dc), gold, 3);
          }
        }
      }
    } else {
      Sfx.buzz(1);
    }
    final words = [tr('Хорошо!', 'Good!', 'Жакшы!'), tr('Отлично!', 'Great!', 'Эң сонун!'), tr('Супер!', 'Super!', 'Супер!'), tr('Невероятно!', 'Amazing!', 'Укмуш!')];
    if (ev.n >= 4 || ev.blasts.isNotEmpty) {
      _combo(
        ev.blasts.length > 1
            ? tr('Цепная реакция!', 'Chain reaction!', 'Чынжырлуу реакция!')
            : ev.blasts.isNotEmpty
            ? tr('Бабах!', 'Boom!', 'Бум!')
            : words[math.min(ev.n, 7) - 4],
      );
    }
    _afterMove(before);
    if (game.gems > gemsBefore) {
      sfx.gem();
      toast(game.gems - gemsBefore > 1 ? tr('Кристаллы на дне!', 'Gems at the bottom!', 'Кристаллдар түбүндө!') : tr('Кристалл на дне!', 'A gem reached the bottom!', 'Кристалл түбүндө!'));
    } else if (ev.bomb != null) {
      toast(tr('Бомба готова!', 'Bomb ready!', 'Бомба даяр!'));
    } else if (ev.shuffled) {
      toast(tr('Ходов не было — перемешали', 'No moves left — reshuffled', 'Жүрүш жок болчу — аралаштырдык'));
    }
    for (final p in ev.rescued) {
      final t = game.board[p.r][p.c];
      if (t != null) flips[t.id] = (flips[t.id] ?? 0) + 1;
    }
    if (ev.unlocked.isNotEmpty) {
      sfx.unlock();
      for (final p in ev.unlocked) {
        _shards(p, const Color(0xFF5B6478), 4);
      }
      if (!game.won()) toast(ev.unlocked.length > 1 ? tr('Открыто замков: ${ev.unlocked.length}', 'Locks opened: ${ev.unlocked.length}', 'Ачылган кулпулар: ${ev.unlocked.length}') : tr('Замок открыт!', 'Lock opened!', 'Кулпу ачылды!'));
    }
    if (ev.defused > 0 && !game.won()) toast(ev.defused > 1 ? tr('Бомбы обезврежены!', 'Bombs defused!', 'Бомбалар зыянсыздандырылды!') : tr('Бомба обезврежена!', 'Bomb defused!', 'Бомба зыянсыздандырылды!'));
    if (game.tiles.any((t) => t.timer > 0 && t.timer <= 2) && !ev.boom) sfx.tick();
    if (ev.boom) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (!mounted) return;
        final where = _find(ev.boomAt) ?? const P(3, 3);
        _blast(where);
        _shards(where, acc, 14);
        sfx.boom();
        Sfx.buzz(2);
        quake.forward(from: 0);
      });
    }
    // lifetime stats, today's tasks, achievements and the endless record
    final r = Reporter()
      ..move(
        len: path.length,
        blasts: ev.blasts.length,
        x2: ev.x2,
        ice: math.max(0, iceBefore - _iceTotal()),
        unlocked: ev.unlocked.length,
        gems: game.gems - gemsBefore,
        defused: ev.defused,
        gained: ev.gained,
      );
    if (endless) {
      if (game.score > save.endless) {
        if (endlessStart > 0 && !recordShown) {
          recordShown = true;
          toast(tr('Новый рекорд!', 'New record!', 'Жаңы рекорд!'), important: true);
        }
        save.endless = game.score;
      }
      save.endlessChains = math.max(save.endlessChains, game.chains);
    }
    _report(r);
    setState(() {});
    Future.delayed(Duration(milliseconds: ev.boom ? 750 : 450), () {
      if (!mounted) return;
      busy = false;
      if (game.won()) {
        _win();
      } else if (game.lost()) {
        _lose();
      }
      setState(() {});
    });
  }

  P? _find(int id) {
    for (var r = 0; r < N; r++) {
      for (var c = 0; c < N; c++) {
        if (game.board[r][c]?.id == id) return P(r, c);
      }
    }
    return null;
  }

  Map<int, _Ghost> _snapshot() => {
    for (var r = 0; r < N; r++)
      for (var c = 0; c < N; c++)
        if (game.board[r][c] != null) game.board[r][c]!.id: _Ghost(game.board[r][c]!, r, c, game.board[r][c]!.t == Kind.gem),
  };

  // tiles that left the board shrink away; new tiles start above their column
  void _afterMove(Map<int, _Ghost> before) {
    final now = <int>{};
    final maxFrom = <int, int>{};
    for (var r = 0; r < N; r++) {
      for (var c = 0; c < N; c++) {
        final t = game.board[r][c];
        if (t == null) continue;
        now.add(t.id);
        if (!before.containsKey(t.id) && t.from > 0) maxFrom[c] = math.max(maxFrom[c] ?? 0, t.from);
      }
    }
    for (var r = 0; r < N; r++) {
      for (var c = 0; c < N; c++) {
        final t = game.board[r][c];
        if (t == null || before.containsKey(t.id)) continue;
        starts[t.id] = t.from > 0 ? r - (maxFrom[c] ?? 1) - .3 : r.toDouble();
        t.from = 0;
      }
    }
    for (final g in before.values) {
      if (!now.contains(g.t.id)) ghosts[g.t.id] = g;
    }
    final gone = {
      for (final g in before.values)
        if (!now.contains(g.t.id)) g.t.id,
    };
    Future.delayed(const Duration(milliseconds: 520), () {
      if (mounted) setState(() => ghosts.removeWhere((id, _) => gone.contains(id)));
    });
  }

  // ---------- boosters ----------
  bool get _canUndo => !freePlay && undoSnap != null && undos > 0 && _canPlay();

  // puts the board back as it was before the last chain; the tiles are simply redrawn
  void _undo() {
    if (!_canUndo) return;
    game.restore(undoSnap!);
    undoSnap = null;
    undos--;
    helped = true;
    _clearHint();
    sfx.pick(2);
    setState(() {
      gen++;
      rows.clear();
      starts.clear();
      ghosts.clear();
      fx.clear();
      sel = [];
      hammerMode = false;
      fresh = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => fresh = false);
  }

  void _useHammer(Offset o) {
    final p = _cellAt(o, loose: true);
    if (p == null) return;
    final t = game.board[p.r][p.c];
    if (t == null || t.t == Kind.gem) {
      toast(tr('Молотком можно разбить плитку или камень', 'The hammer breaks a tile or a stone', 'Балка менен плитканы же ташты талкалоого болот'));
      return;
    }
    final color = t.t == Kind.stone ? const Color(0xFFA7AFBA) : digitColors[t.v]!.$1;
    final before = _snapshot();
    final iceBefore = _iceTotal(), gemsBefore = game.gems, defusedBefore = game.defused;
    if (!game.hammer(p.r, p.c)) return;
    if (hammers > 0) {
      hammers--;
    } else {
      save.bonusHammers--; // the level's own hammer goes first, then bought ones
      save.store();
    }
    hammerMode = false;
    undoSnap = null;
    helped = true;
    sfx.hammer();
    Sfx.buzz(2);
    _shards(p, color, 10);
    _blast(p);
    quake.forward(from: 0);
    _afterMove(before);
    _report(Reporter()..move(ice: math.max(0, iceBefore - _iceTotal()), gems: game.gems - gemsBefore, defused: game.defused - defusedBefore));
    setState(() {});
    if (game.won()) {
      busy = true;
      Future.delayed(const Duration(milliseconds: 450), () {
        if (!mounted) return;
        busy = false;
        _win();
      });
    }
  }

  void _toggleHammer() {
    if (!_canPlay()) return;
    if (hammerMode) return setState(() => hammerMode = false);
    if (hammers + save.bonusHammers == 0) return;
    _clearHint();
    _hideTutorial();
    setState(() {
      sel = [];
      hammerMode = true;
    });
    toast(tr('Нажмите на плитку или камень', 'Tap a tile or a stone', 'Плитканы же ташты басыңыз'));
  }

  void _shuffle() {
    if (!_canPlay() || shuffles == 0) return;
    _clearHint();
    game.shuffle();
    shuffles--;
    undoSnap = null;
    helped = true;
    sfx.ok(4);
    for (final t in game.tiles) {
      flips[t.id] = (flips[t.id] ?? 0) + 1;
    }
    setState(() {
      sel = [];
      hammerMode = false;
    });
    if (tut.isNotEmpty) _showTutorial(); // the old path is gone
  }

  // the level's own hints go first, then the bonus ones from streaks and tasks
  int get hintsLeft => hints + save.bonusHints;

  void _hint() {
    if (hintsLeft == 0 || !_canPlay()) return;
    final p = bestChain(game);
    if (p == null) return;
    hintTimer?.cancel();
    _hideTutorial();
    setState(() {
      if (hints > 0) {
        hints--;
      } else {
        save.bonusHints--;
        save.store();
      }
      hintsUsed++;
      helped = true;
      hint = p;
    });
    hintTimer = Timer(const Duration(milliseconds: 2600), _clearHint);
  }

  void _clearHint() {
    hintTimer?.cancel();
    if (hint.isNotEmpty && mounted) setState(() => hint = []);
  }

  // ---------- effects ----------
  void _addFx(Widget Function(VoidCallback done) make) {
    late Widget w;
    final id = fxId++;
    void done() {
      if (mounted) setState(() => fx.remove(w));
    }

    w = KeyedSubtree(key: ValueKey('fx$id'), child: make(done));
    fx.add(w);
  }

  Offset _center(P p) => Offset((p.c + .5) * cell, (p.r + .5) * cell);

  void _shards(P p, Color color, int n) {
    if (p.r < 0 || p.c < 0 || p.r >= N || p.c >= N) return;
    final rnd = math.Random();
    for (var i = 0; i < n; i++) {
      final a = rnd.nextDouble() * math.pi * 2, dist = cell * (.5 + rnd.nextDouble() * .9);
      _addFx((done) => Shard(at: _center(p), to: Offset(math.cos(a), math.sin(a)) * dist, color: color, spin: rnd.nextDouble() * 9 - 4.5, done: done));
    }
  }

  void _float(String s, P p) => _addFx((done) => FloatText(at: _center(p), text: s, ink: th.ink, outline: th.card, done: done));
  void _blast(P p) => _addFx((done) => BlastRing(at: _center(p), size: cell * 3, done: done));
  void _combo(String s) => _addFx((done) => ComboText(text: s, size: cell * .8, outline: th.card, done: done));

  // ---------- drawing ----------
  @override
  Widget build(BuildContext context) {
    watchPrefs(context);
    final goals = game.goals();
    // leaving endless mode shows the result first, with a way to put it on the leaderboard
    return PopScope(
      canPop: !endless || game.chains == 0 || leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _endlessEnd();
      },
      child: Scaffold(
        backgroundColor: th.mesh != null ? Colors.transparent : th.bg,
        body: Stack(
          children: [
            Positioned.fill(child: Backdrop(th)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(
                  children: [
                    _header(),
                    const SizedBox(height: 10),
                    _ruleBar(),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final g in goals) _goalChip(g),
                        if (freePlay)
                          _chip(
                            goalIcon(const GoalState(GoalKind.score, done: false), 26),
                            tr('рекорд ${endless ? endlessStart : save.marathon}', 'record ${endless ? endlessStart : save.marathon}', 'рекорд ${endless ? endlessStart : save.marathon}'),
                            false,
                          ),
                        if (endless) _chip(Icon(Icons.link_rounded, size: 24, color: th.muted), count(game.chains, 'цепочка', 'цепочки', 'цепочек', 'chain', 'chains', 'чынжыр'), false),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          cell = (math.min(box.maxWidth - 16, box.maxHeight - 16) / N).floorToDouble().clamp(30, 72);
                          return Center(child: _board());
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    _tools(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool leaving = false, endCardOpen = false;
  Future<void> _endlessEnd() async {
    if (busy || endCardOpen) return;
    endCardOpen = true;
    final got = paid ? 0 : game.score ~/ 1000;
    if (!paid) save.leaguePts(game.score ~/ 200);
    paid = true;
    if (got > 0) save.earn(got);
    save.store();
    final a = await showCard(context, th, endlessEnd(context, th, game.score, game.chains, coins: got));
    endCardOpen = false;
    if (!mounted) return;
    if (a == 'again') _restart();
    if (a == 'menu') {
      setState(() => leaving = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  Widget _header() {
    final title = switch (mode) {
      Mode.marathon => tr('Марафон', 'Marathon', 'Марафон'),
      Mode.endless => tr('Бесконечная игра', 'Endless', 'Чексиз оюн'),
      Mode.daily => '${tr('Задача дня', 'Daily puzzle', 'Күндүн тапшырмасы')} · ${level.n}',
      Mode.level => tr('Уровень ${level.n}', 'Level ${level.n}', '${level.n}-деңгээл'),
      Mode.custom => tr('Свой уровень', 'Custom level', 'Өз деңгээлиңиз'),
    };
    final sub = switch (mode) {
      Mode.marathon => tr('Рекорд: ${save.marathon}', 'Record: ${save.marathon}', 'Рекорд: ${save.marathon}'),
      Mode.endless => tr('Рекорд: ${save.endless}', 'Record: ${save.endless}', 'Рекорд: ${save.endless}'),
      Mode.custom => tr('Уровень из конструктора', 'Constructor level', 'Конструктордогу деңгээл'),
      _ => tr('Глава ${level.chapter + 1} · ${chName(level.chapter)}', 'Chapter ${level.chapter + 1} · ${chName(level.chapter)}', '${level.chapter + 1}-бөлүм · ${chName(level.chapter)}'),
    };
    return Row(
      children: [
        Chunky(
          onTap: () => Navigator.of(context).maybePop(),
          face: th.card,
          edge: th.line,
          radius: 14,
          depth: 3,
          padding: const EdgeInsets.all(11),
          border: Border.all(color: th.line, width: 2),
          child: Icon(Icons.arrow_back_rounded, color: th.ink, size: 22),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 13,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: nunito(12.5, weight: 700, color: onBg(th, accentInk(th))),
              ),
              // long titles ("Бесконечная игра") shrink instead of being cut
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(title, maxLines: 1, style: nunito(19, weight: 900, color: onBg(th, th.ink))),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: chunky(th.card, th.line, radius: 14, depth: 3, border: Border.all(color: th.line, width: 2)),
            child: Column(
              children: [
                Text(tr('ОЧКИ', 'POINTS', 'УПАЙ'), style: nunito(10.5, weight: 800, color: th.muted, spacing: .8)),
                TweenAnimationBuilder<double>(
                  key: ValueKey(game.score),
                  tween: Tween(begin: 1.25, end: 1),
                  duration: const Duration(milliseconds: 300),
                  builder: (_, s, child) => Transform.scale(scale: s, child: child),
                  child: Text('${game.score}', style: nunito(19, weight: 900, color: th.ink, height: 1.1)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        _movesRing(),
      ],
    );
  }

  Widget _movesRing() {
    if (endless) {
      // no moves to count: the ring shows the stage and fills up towards the next one
      return SizedBox(
        width: 62,
        height: 62,
        child: CustomPaint(
          painter: RingPainter((game.chains % 10) / 10, const Color(0xFF14B8A6), th.line, th.card),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('∞', style: nunito(22, weight: 900, color: th.ink, height: 1)),
                Text(tr('этап ${game.stage()}', 'stage ${game.stage()}', '${game.stage()}-баскыч'), style: nunito(9.5, weight: 800, color: th.muted, height: 1.1)),
              ],
            ),
          ),
        ),
      );
    }
    final low = game.moves <= 3 && !game.won();
    return SizedBox(
      width: 62,
      height: 62,
      child: CustomPaint(
        painter: RingPainter(game.moves / level.moves, low ? acc : ok, th.line, th.card),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${game.moves}', style: nunito(22, weight: 900, color: low ? acc : th.ink, height: 1)),
              Text(isEn ? (game.moves == 1 ? 'move' : 'moves') : isKy ? 'жүрүш' : ruPlural(game.moves, 'ход', 'хода', 'ходов'), style: nunito(9.5, weight: 800, color: th.muted, height: 1.1)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ruleBar() {
    final ci = level.chapter, vals = [for (final p in sel) game.board[p.r][p.c]?.v ?? 0];
    final okNow = sel.isNotEmpty && game.ruleOk(vals);
    String? run;
    String? small;
    var over = false;
    if (sel.isNotEmpty) {
      final v = game.running(sel), t = level.target;
      run = v < 0 && level.rule == Rule.div ? '—' : '$v';
      if (level.rule == Rule.mult) small = v % t != 0 ? tr('ост. ${v % t}', 'rem. ${v % t}', 'калд. ${v % t}') : tr('делится', 'divides', 'бөлүнөт');
      if (level.rule == Rule.ladder) small = tr('из $t+', 'of $t+', '$t+ ичинен');
      over = switch (level.rule) {
        Rule.sum || Rule.mirror => v > t,
        Rule.prod => v > t || t % v != 0,
        Rule.div => v < 0 || v < t,
        Rule.ladder => !_ladderSoFar(vals),
        Rule.mult || Rule.alt => false, // any next digit can still fix these
      };
    }
    return AnimatedBuilder(
      animation: shake,
      builder: (_, child) => child!,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
        decoration: chunky(th.card, th.line, radius: 20, border: Border.all(color: th.line, width: 2)),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                TweenAnimationBuilder<double>(
                  key: ValueKey(level.target),
                  tween: Tween(begin: freePlay ? 1.35 : 1, end: 1),
                  duration: const Duration(milliseconds: 400),
                  builder: (_, s, child) => Transform.scale(scale: s, child: child),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 58),
                    height: 58,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: chunky(chColors[ci], darker(chColors[ci]), radius: 16),
                    child: Text('${level.target}', style: nunito(27, weight: 900, color: chText(ci))),
                  ),
                ),
                Positioned(
                  top: -8,
                  right: -8,
                  child: Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: th.dark ? const Color(0xFF0D1019) : const Color(0xFF1F2433),
                      shape: BoxShape.circle,
                      border: Border.all(color: th.card, width: 2),
                    ),
                    child: Text(rules[level.rule]!.op, style: nunito(14, weight: 900, color: Colors.white)),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ruleTitleOf(level), style: nunito(16.5, weight: 900, color: th.ink)),
                  Text(ruleDesc(level.rule, level.target), style: nunito(13.5, weight: 700, color: th.muted)),
                ],
              ),
            ),
            AnimatedOpacity(
              opacity: run == null ? 0 : 1,
              duration: const Duration(milliseconds: 120),
              child: Container(
                constraints: const BoxConstraints(minWidth: 58),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                decoration: BoxDecoration(
                  color: okNow
                      ? ok
                      : over
                      ? acc
                      : th.bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: okNow
                        ? ok
                        : over
                        ? acc
                        : th.line,
                    width: 2,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(run ?? '0', style: nunito(20, weight: 900, color: okNow || over ? Colors.white : th.ink, height: 1.1)),
                    if (small != null) Text(small, style: nunito(10, weight: 800, color: okNow || over ? Colors.white : th.muted)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _ladderSoFar(List<int> v) {
    if (v.length < 2) return true;
    final d = v[1] - v[0];
    if (d.abs() != 1) return false;
    for (var i = 1; i < v.length; i++) {
      if (v[i] - v[i - 1] != d) return false;
    }
    return true;
  }

  Widget _chip(Widget icon, String text, bool done) => AnimatedContainer(
    duration: const Duration(milliseconds: 300),
    padding: const EdgeInsets.fromLTRB(5, 5, 13, 5),
    decoration: BoxDecoration(
      color: done ? (th.dark ? ok.withValues(alpha: .18) : const Color(0xFFE3F8EC)) : th.card,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: done ? ok : th.line, width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 8),
        Text(done ? '$text ✓' : text, style: nunito(15.5, weight: 900, color: done ? (th.dark ? const Color(0xFF7BE3A8) : okD) : th.ink)),
      ],
    ),
  );

  Widget _goalChip(GoalState g) => _chip(goalIcon(g, 28), goalText(g), g.done);

  Widget _tools() {
    final list = <(Widget, VoidCallback?, int?, bool)>[
      (Icon(Icons.lightbulb_rounded, color: th.ink, size: 24), hintsLeft > 0 ? _hint : null, hintsLeft, false),
      (Icon(Icons.gavel_rounded, color: th.ink, size: 24), hammers + save.bonusHammers > 0 || hammerMode ? _toggleHammer : null, hammers + save.bonusHammers, hammerMode),
      (Icon(Icons.shuffle_rounded, color: th.ink, size: 24), shuffles > 0 ? _shuffle : null, shuffles, false),
      if (!freePlay) (Text('↶', style: nunito(24, weight: 900, color: th.ink, height: 1)), _canUndo ? _undo : null, undos, false),
      (
        Text('?', style: nunito(21, weight: 900, color: th.ink)),
        () {
          showCard(context, th, rulesCard(context, th, level.chapter));
        },
        null,
        false,
      ),
      (Icon(Icons.settings_rounded, color: th.ink, size: 24), _settings, null, false),
      (
        Icon(Icons.refresh_rounded, color: th.ink, size: 24),
        () {
          if (!busy) _restart();
        },
        null,
        false,
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // all the buttons fit in one row on a narrow phone
        const gap = 7.0;
        final w = math.min(54.0, (box.maxWidth - gap * (list.length - 1)) / list.length);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < list.length; i++) ...[if (i > 0) const SizedBox(width: gap), _tool(list[i].$1, list[i].$2, w, badge: list[i].$3, active: list[i].$4)],
          ],
        );
      },
    );
  }

  Widget _tool(Widget icon, VoidCallback? onTap, double w, {int? badge, bool active = false}) => Stack(
    clipBehavior: Clip.none,
    children: [
      Chunky(
        onTap: onTap,
        face: active ? gold : th.card,
        edge: active ? goldD : th.line,
        radius: 14,
        depth: 4,
        padding: EdgeInsets.zero,
        border: Border.all(color: active ? goldD : th.line, width: 2),
        child: SizedBox(
          width: w - 4,
          height: 44 - 4,
          child: Center(child: icon),
        ),
      ),
      if (badge != null)
        Positioned(
          top: -8,
          right: -6,
          child: Container(
            constraints: const BoxConstraints(minWidth: 21),
            height: 21,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: gold,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: th.bg, width: 2),
            ),
            child: Text('$badge', style: nunito(11.5, weight: 900, color: const Color(0xFF5A3F00))),
          ),
        ),
    ],
  );

  Widget _board() {
    final size = cell * N;
    final vals = [for (final p in sel) game.board[p.r][p.c]?.v ?? 0];
    final good = sel.isNotEmpty && game.ruleOk(vals);
    final selSet = sel.toSet(), hintSet = hint.toSet();
    final children = <Widget>[];
    // ghosts of tiles that just left
    for (final g in ghosts.values) {
      children.add(
        Positioned(
          key: ValueKey('g$gen-${g.t.id}'),
          left: g.c * cell,
          top: g.r * cell,
          width: cell,
          height: cell,
          child: GhostTile(tile: g.t, size: cell, gem: g.gem),
        ),
      );
    }
    for (var r = 0; r < N; r++) {
      for (var c = 0; c < N; c++) {
        final t = game.board[r][c];
        if (t == null) continue;
        final p = P(r, c);
        final from = rows[t.id]?.toDouble() ?? starts.remove(t.id) ?? r.toDouble();
        final born = !fresh && !rows.containsKey(t.id) && from == r.toDouble();
        rows[t.id] = r;
        children.add(
          FallingTile(
            key: ValueKey('$gen-${t.id}'),
            tile: t,
            col: c,
            row: r.toDouble(),
            start: fresh ? r.toDouble() : from,
            cell: cell,
            born: born,
            flip: flips[t.id] ?? 0,
            selected: selSet.contains(p),
            good: good,
            hint: hintSet.contains(p),
            wobble: hammerMode && t.t != Kind.gem,
          ),
        );
      }
    }
    rows.removeWhere((id, _) => !game.tiles.any((t) => t.id == id));
    final hazard = th.pattern == Pattern.hazard;
    final frame = Container(
      width: size + 20,
      height: size + 20,
      decoration: BoxDecoration(
        color: hazard ? null : th.card,
        gradient: hazard
            ? LinearGradient(
                colors: [const Color(0xFFFF8A1F), const Color(0xFFFF8A1F), th.frameD, th.frameD],
                stops: const [0, .5, .5, 1],
                begin: const Alignment(-1, -1),
                end: const Alignment(-.88, -.88),
                tileMode: TileMode.repeated,
              )
            : null,
        borderRadius: th.frameRadius,
        border: hazard ? null : Border.all(color: th.frame, width: th.frameWidth),
        boxShadow: [
          BoxShadow(color: th.frameD, offset: Offset(0, isBright ? 10 : 5), blurRadius: isBright ? 26 : 0),
          if (level.chapter == 10) BoxShadow(color: gold.withValues(alpha: .18), blurRadius: 40),
        ],
      ),
      child: hazard
          ? Container(
              margin: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(18)),
            )
          : null,
    );
    return AnimatedBuilder(
      animation: Listenable.merge([quake, shake]),
      builder: (_, child) {
        final q = quake.isAnimating ? math.sin(quake.value * math.pi * 6) * 4 * (1 - quake.value) : 0.0;
        final s = shake.isAnimating ? math.sin(shake.value * math.pi * 4) * 5 * (1 - shake.value) : 0.0;
        return Transform.translate(offset: Offset(q + s, q * .7), child: child);
      },
      child: SizedBox(
        width: size + 20,
        height: size + 20,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            frame,
            Positioned(
              left: 10,
              top: 10,
              width: size,
              height: size,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => _down(e.localPosition),
                onPointerMove: (e) => _move(e.localPosition),
                onPointerUp: (_) => _up(),
                onPointerCancel: (_) => setState(() => sel = []),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // empty cell dots
                    Positioned.fill(child: CustomPaint(painter: DotsPainter(cell, th.bg))),
                    // clip falling tiles, with room for the badges on edge tiles
                    Positioned(
                      left: -8,
                      top: -8,
                      right: -8,
                      bottom: 0,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                          child: Stack(clipBehavior: Clip.none, children: children),
                        ),
                      ),
                    ),
                    // ice over the tiles: the digit stays visible
                    for (var r = 0; r < N; r++)
                      for (var c = 0; c < N; c++)
                        if (game.ice[r][c] > 0)
                          Positioned(
                            left: c * cell + 3,
                            top: r * cell + 3,
                            width: cell - 6,
                            height: cell - 10,
                            child: IgnorePointer(child: CustomPaint(painter: IcePainter(game.ice[r][c]))),
                          ),
                    // portals: the two cells of a pair share a colour ring
                    for (final (i, pt) in (level.portals ?? const <List<int>>[]).indexed)
                      for (final (r, c) in [(pt[0], pt[1]), (pt[2], pt[3])])
                        Positioned(
                          left: c * cell + 1,
                          top: r * cell + 1,
                          width: cell - 2,
                          height: cell - 6,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: portalColors[i % portalColors.length], width: 3),
                              ),
                            ),
                          ),
                        ),
                    Positioned.fill(
                      child: IgnorePointer(child: CustomPaint(painter: ChainPainter(sel, cell, good, th.ink))),
                    ),
                    ...fx,
                    if (tut.isNotEmpty)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: TutorialHand(key: ValueKey(tut.map((p) => p.hashCode).join(',')), path: tut, cell: cell),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (tut.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                top: -15,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F2433),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: th.card, width: 2),
                      ),
                      child: Text(tr('Проведите пальцем по этим плиткам', 'Slide your finger over these tiles', 'Манжаңызды ушул плиткалардын үстүнөн жүргүзүңүз'), style: nunito(13, weight: 900, color: Colors.white)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------- the tutorial: a finger slides along the chain, over and over ----------
class TutorialHand extends StatefulWidget {
  final List<P> path;
  final double cell;
  const TutorialHand({super.key, required this.path, required this.cell});
  @override
  State<TutorialHand> createState() => _TutorialHandState();
}

class _TutorialHandState extends State<TutorialHand> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cell = widget.cell, pts = [for (final p in widget.path) Offset((p.c + .5) * cell, (p.r + .5) * cell)];
    return AnimatedBuilder(
      animation: c,
      builder: (_, _) {
        // 0–.15 press on the first tile, .15–.8 slide, .8–1 lift and fade
        final t = c.value, k = ((t - .15) / .65).clamp(0.0, 1.0) * (pts.length - 1);
        final i = k.floor().clamp(0, pts.length - 2), at = Offset.lerp(pts[i], pts[i + 1], Curves.easeInOut.transform(k - i))!;
        final opacity = t < .1
            ? t / .1
            : t > .85
            ? (1 - (t - .85) / .15)
            : 1.0;
        final press = t < .15 ? 1 - t / .15 * .15 : .85;
        final done = (k.ceil()).clamp(0, pts.length - 1);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // the trail so far
            CustomPaint(size: Size.infinite, painter: _TrailPainter([...pts.take(done), at], cell, opacity)),
            Positioned(
              left: at.dx - cell * .28,
              top: at.dy - cell * .08,
              child: Opacity(
                opacity: opacity.clamp(0, 1),
                child: Transform.scale(
                  scale: press,
                  alignment: Alignment.topCenter,
                  child: Text(
                    '👆',
                    style: TextStyle(
                      fontSize: cell * .62,
                      shadows: const [Shadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 2))],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TrailPainter extends CustomPainter {
  final List<Offset> pts;
  final double cell, opacity;
  _TrailPainter(this.pts, this.cell, this.opacity);
  @override
  void paint(Canvas canvas, Size s) {
    if (pts.length < 2) return;
    canvas.drawPath(
      Path()..addPolygon(pts, false),
      Paint()
        ..color = Colors.white.withValues(alpha: .75 * opacity.clamp(0, 1))
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * .16
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TrailPainter o) => true;
}

// ---------- painters and animated pieces ----------
class RingPainter extends CustomPainter {
  final double part;
  final Color color, track, fill;
  RingPainter(this.part, this.color, this.track, this.fill);
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.width / 2 - 4;
    canvas.drawCircle(c, r, Paint()..color = fill);
    final st = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, st..color = track);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, math.pi * 2 * part.clamp(0, 1), false, st..color = color);
  }

  @override
  bool shouldRepaint(RingPainter o) => o.part != part || o.color != color || o.fill != fill;
}

class DotsPainter extends CustomPainter {
  final double cell;
  final Color color;
  DotsPainter(this.cell, this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = color;
    for (var r = 0; r < N; r++) {
      for (var c = 0; c < N; c++) {
        canvas.drawCircle(Offset((c + .5) * cell, (r + .5) * cell), cell * .21, p);
      }
    }
  }

  @override
  bool shouldRepaint(DotsPainter o) => o.cell != cell || o.color != color;
}

class ChainPainter extends CustomPainter {
  final List<P> sel;
  final double cell;
  final bool good;
  final Color ink;
  ChainPainter(this.sel, this.cell, this.good, this.ink);
  @override
  void paint(Canvas canvas, Size s) {
    if (sel.isEmpty) return;
    final pts = [for (final p in sel) Offset((p.c + .5) * cell, (p.r + .5) * cell)];
    final line = Paint()
      ..color = good ? ok.withValues(alpha: .6) : ink.withValues(alpha: .3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * .2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..addPolygon(pts, false), line);
    final dot = Paint()..color = good ? ok : ink.withValues(alpha: .45);
    for (final o in pts) {
      canvas.drawCircle(o, cell * .09, dot);
    }
  }

  @override
  bool shouldRepaint(ChainPainter o) => true;
}

class FallingTile extends StatefulWidget {
  final Tile tile;
  final int col, flip;
  final double row, start, cell;
  final bool born, selected, good, hint, wobble;
  const FallingTile({
    super.key,
    required this.tile,
    required this.col,
    required this.row,
    required this.start,
    required this.cell,
    this.born = false,
    this.flip = 0,
    this.selected = false,
    this.good = false,
    this.hint = false,
    this.wobble = false,
  });
  @override
  State<FallingTile> createState() => _FallingTileState();
}

class _FallingTileState extends State<FallingTile> with TickerProviderStateMixin {
  late double from = widget.start, to = widget.row;
  late final fall = AnimationController(vsync: this);
  late final pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
  late final flipC = AnimationController(vsync: this, duration: const Duration(milliseconds: 550));
  late final wob = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  late final hintC = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  static const curve = Cubic(.3, 1.3, .55, 1);

  @override
  void initState() {
    super.initState();
    _go();
    if (widget.born) pop.forward(from: 0);
    _loops();
  }

  void _loops() {
    widget.wobble ? wob.repeat() : wob.stop();
    widget.hint
        ? hintC.repeat(reverse: true)
        : (hintC
            ..stop()
            ..value = 0);
  }

  void _go() {
    final dist = (to - from).abs();
    if (dist < .001) {
      fall.value = 1;
      return;
    }
    fall.duration = Duration(milliseconds: (160 + dist * 70).round());
    fall.forward(from: 0);
  }

  @override
  void didUpdateWidget(FallingTile old) {
    super.didUpdateWidget(old);
    if (widget.row != to) {
      from = _y();
      to = widget.row;
      _go();
    }
    if (widget.flip != old.flip) flipC.forward(from: 0);
    if (widget.wobble != old.wobble || widget.hint != old.hint) _loops();
  }

  double _y() => from + (to - from) * curve.transform(fall.value.clamp(0, 1));

  @override
  void dispose() {
    fall.dispose();
    pop.dispose();
    flipC.dispose();
    wob.dispose();
    hintC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cell = widget.cell;
    return AnimatedBuilder(
      animation: Listenable.merge([fall, pop, flipC, wob, hintC]),
      builder: (_, child) {
        var m = Matrix4.identity();
        if (pop.isAnimating) {
          final v = pop.value, s = v < .7 ? v / .7 * 1.18 : 1.18 - (v - .7) / .3 * .18;
          m = Matrix4.identity()
            ..translateByDouble(cell / 2, cell / 2, 0, 1)
            ..scaleByDouble(s, s, 1, 1)
            ..translateByDouble(-cell / 2, -cell / 2, 0, 1);
        }
        if (flipC.isAnimating) {
          final sx = (math.cos(flipC.value * math.pi * 2)).abs().clamp(.05, 1.0);
          m = Matrix4.identity()
            ..translateByDouble(cell / 2, 0, 0, 1)
            ..scaleByDouble(sx, 1.0, 1, 1)
            ..translateByDouble(-cell / 2, 0, 0, 1);
        }
        if (wob.isAnimating) {
          m = Matrix4.identity()
            ..translateByDouble(cell / 2, cell / 2, 0, 1)
            ..rotateZ(math.sin(wob.value * math.pi * 2) * .05)
            ..translateByDouble(-cell / 2, -cell / 2, 0, 1);
        }
        return Positioned(
          left: widget.col * cell,
          top: _y() * cell + (widget.hint ? -4 * hintC.value : 0),
          width: cell,
          height: cell,
          child: Transform(transform: m, child: child),
        );
      },
      child: TileFace(widget.tile, cell, selected: widget.selected, good: widget.good, hint: widget.hint),
    );
  }
}

class GhostTile extends StatefulWidget {
  final Tile tile;
  final double size;
  final bool gem;
  const GhostTile({super.key, required this.tile, required this.size, this.gem = false});
  @override
  State<GhostTile> createState() => _GhostTileState();
}

class _GhostTileState extends State<GhostTile> with SingleTickerProviderStateMixin {
  late final c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.gem ? 480 : 220),
  )..forward();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (_, child) => Opacity(
      opacity: (1 - c.value).clamp(0, 1),
      child: Transform.translate(
        offset: Offset(0, widget.gem ? c.value * 30 : 0),
        child: Transform.scale(scale: widget.gem ? 1 + c.value * .6 : 1 - c.value * .8, child: child),
      ),
    ),
    child: TileFace(widget.tile, widget.size),
  );
}

abstract class _OneShot extends StatefulWidget {
  final VoidCallback done;
  final int ms;
  const _OneShot({super.key, required this.done, required this.ms});
  Widget paint(BuildContext context, double t);
  @override
  State<_OneShot> createState() => _OneShotState();
}

class _OneShotState extends State<_OneShot> with SingleTickerProviderStateMixin {
  late final c =
      AnimationController(
          vsync: this,
          duration: Duration(milliseconds: widget.ms),
        )
        ..forward().whenComplete(() {
          if (mounted) widget.done();
        });
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: c, builder: (context, _) => widget.paint(context, c.value));
}

class Shard extends _OneShot {
  final Offset at, to;
  final Color color;
  final double spin;
  const Shard({super.key, required this.at, required this.to, required this.color, required this.spin, required super.done}) : super(ms: 650);
  @override
  Widget paint(BuildContext context, double t) {
    final e = Curves.easeOutCubic.transform(t);
    final p = at + to * e;
    return Positioned(
      left: p.dx - 5,
      top: p.dy - 5,
      child: Opacity(
        opacity: 1 - t,
        child: Transform.rotate(
          angle: spin * e,
          child: Transform.scale(
            scale: 1 - t * .7,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
            ),
          ),
        ),
      ),
    );
  }
}

class FloatText extends _OneShot {
  final Offset at;
  final String text;
  final Color ink, outline;
  const FloatText({super.key, required this.at, required this.text, required this.ink, required this.outline, required super.done}) : super(ms: 950);
  @override
  Widget paint(BuildContext context, double t) {
    final rise = t < .2 ? t / .2 * .3 : .3 + (t - .2) / .8 * 1.3;
    final scale = t < .2 ? .6 + t / .2 * .55 : 1.0;
    final style = nunito(24, weight: 900);
    return Positioned(
      left: at.dx - 80,
      width: 160,
      top: at.dy - 18 - rise * 40,
      child: Opacity(
        opacity: t > .6 ? (1 - (t - .6) / .4) : 1,
        child: Transform.scale(
          scale: scale,
          child: Stack(
            children: [
              Text(
                text,
                textAlign: TextAlign.center,
                style: style.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 5
                    ..color = outline,
                ),
              ),
              SizedBox(
                width: 160,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: style.copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BlastRing extends _OneShot {
  final Offset at;
  final double size;
  const BlastRing({super.key, required this.at, required this.size, required super.done}) : super(ms: 450);
  @override
  Widget paint(BuildContext context, double t) {
    final s = size * (.2 + t * .9);
    return Positioned(
      left: at.dx - s / 2,
      top: at.dy - s / 2,
      child: Opacity(
        opacity: 1 - t,
        child: Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: gold, width: (size * .08) * (1 - t) + 2),
          ),
        ),
      ),
    );
  }
}

class ComboText extends _OneShot {
  final String text;
  final double size;
  final Color outline;
  const ComboText({super.key, required this.text, required this.size, required this.outline, required super.done}) : super(ms: 1000);
  @override
  Widget paint(BuildContext context, double t) {
    final scale = t < .25 ? .3 + Curves.easeOutBack.transform(t / .25) * .8 : 1.0 + (t > .7 ? (t - .7) * .15 : 0);
    final style = nunito(size, weight: 900);
    return Positioned.fill(
      child: Center(
        child: Opacity(
          opacity: t < .25
              ? t / .25
              : t > .7
              ? 1 - (t - .7) / .3
              : 1,
          child: Transform.translate(
            offset: Offset(0, t > .7 ? -(t - .7) * 100 : 0),
            child: Transform.rotate(
              angle: -.07,
              child: Transform.scale(
                scale: scale,
                child: Stack(
                  children: [
                    Text(
                      text,
                      style: style.copyWith(
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 8
                          ..color = outline,
                      ),
                    ),
                    Text(text, style: style.copyWith(color: acc)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

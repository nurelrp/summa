// The level constructor: a player builds a level and shares it as a code. The codes are the same as on the website
// (encodeLevel/decodeLevel in logic.dart), so a level made in the app opens on the site and back.
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cards.dart';
import 'progress.dart' show siteUrl;
import 'game_screen.dart';
import 'logic.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

const _draftKey = 'summa.draft'; // kept apart from the save: the cloud copy does not carry half-made levels

// the level being built; a cell is 0–2 ice (+3 a lock) or 6–7 a stone, as in the level codes
class Draft {
  Rule rule = Rule.sum;
  int target = 12, moves = 20, score = 0, dv = 0, dc = 10, gems = 0, bombs = 0, fuse = 8;
  List<int> cells = List.filled(N * N, 0);
  List<List<int>> portals = []; // pairs of cell numbers

  Map<String, dynamic> toJson() =>
      {'rule': rule.name, 'target': target, 'moves': moves, 'score': score, 'dv': dv, 'dc': dc, 'gems': gems, 'bombs': bombs, 'fuse': fuse, 'cells': cells, 'portals': portals};

  static Draft fromJson(Map j) {
    final d = Draft();
    try {
      d.rule = Rule.values.firstWhere((r) => r.name == j['rule'], orElse: () => Rule.sum);
      int i(String k, int or) => (j[k] as num?)?.toInt() ?? or;
      d.target = i('target', 12);
      d.moves = i('moves', 20);
      d.score = i('score', 0);
      d.dv = i('dv', 0);
      d.dc = i('dc', 10);
      d.gems = i('gems', 0);
      d.bombs = i('bombs', 0);
      d.fuse = i('fuse', 8);
      final c = [for (final v in (j['cells'] as List? ?? const [])) (v as num).toInt()];
      if (c.length == N * N) d.cells = c;
      d.portals = [for (final p in (j['portals'] as List? ?? const [])) [for (final v in p as List) (v as num).toInt()]];
    } catch (_) {/* a broken draft starts fresh */}
    return d;
  }

  // a level from a code back into the constructor, to change it
  static Draft fromLevel(Level L) {
    final g = L.goals;
    return Draft()
      ..rule = L.rule
      ..target = L.target
      ..moves = L.moves
      ..score = g.score ?? 0
      ..dv = g.digit?.v ?? 0
      ..dc = g.digit?.count ?? 10
      ..gems = g.gems ?? 0
      ..bombs = g.timers ?? 0
      ..fuse = L.timer > 0 ? L.timer : 8
      ..cells = [
        for (var i = 0; i < N * N; i++)
          (L.stones?[i ~/ N][i % N] ?? 0) > 0 ? 5 + L.stones![i ~/ N][i % N] : (L.ice?[i ~/ N][i % N] ?? 0) + ((L.locks?[i ~/ N][i % N] ?? 0) > 0 ? 3 : 0)
      ]
      ..portals = [for (final p in L.portals ?? const <List<int>>[]) [p[0] * N + p[1], p[2] * N + p[3]]];
  }

  Level level() {
    Grid grid(int Function(int v) f) => List.generate(N, (r) => List.generate(N, (c) => f(cells[r * N + c])));
    final L = Level(0, ruleChapter(rule), 0, moves)
      ..rule = rule
      ..target = target
      ..timer = bombs > 0 ? fuse : 0
      ..ice = grid((v) => v >= 6 ? 0 : v % 3)
      ..stones = grid((v) => v >= 6 ? v - 5 : 0)
      ..locks = grid((v) => v >= 3 && v < 6 ? 1 : 0)
      ..portals = portals.isEmpty ? null : [for (final p in portals) [p[0] ~/ N, p[0] % N, p[1] ~/ N, p[1] % N]];
    final g = L.goals;
    if (score > 0) g.score = score;
    if (dv > 0) g.digit = (v: dv, count: dc);
    if (gems > 0) g.gems = gems;
    if (bombs > 0) g.timers = bombs;
    return L;
  }

  /// the code, or null when the level has no goal yet
  String? code() {
    final c = encodeLevel(level());
    return decodeLevel(c) == null ? null : c;
  }
}

String _ctorShare(String code) => tr('Пройдёшь мой уровень в Numo? $siteUrl/#lvl=$code', 'Can you beat my Numo level? $siteUrl/#lvl=$code', 'Numo оюнундагы менин деңгээлимди өтө аласыңбы? $siteUrl/#lvl=$code');

class ConstructorScreen extends StatefulWidget {
  const ConstructorScreen({super.key});
  @override
  State<ConstructorScreen> createState() => _ConstructorScreenState();
}

class _ConstructorScreenState extends State<ConstructorScreen> {
  Draft d = Draft();
  SharedPreferences? prefs;
  int brush = 1, portalFrom = -1;
  String err = '';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      prefs = p;
      final raw = p.getString(_draftKey);
      if (raw != null && mounted) {
        try {
          setState(() => d = Draft.fromJson(jsonDecode(raw) as Map));
        } catch (_) {/* start fresh */}
      }
    });
  }

  void _change(VoidCallback f) {
    setState(() {
      f();
      err = '';
    });
    prefs?.setString(_draftKey, jsonEncode(d.toJson()));
  }

  Future<void> _play(String code) async {
    final a = await Navigator.of(context).push<String>(fadeRoute(GameScreen(mode: Mode.custom, code: code)));
    if (!mounted) return;
    if (a == 'menu') return Navigator.of(context).pop();
    if (a == 'edit') {
      final L = decodeLevel(code);
      if (L != null) _change(() => d = Draft.fromLevel(L));
    }
  }

  String? _ready() {
    final c = d.code();
    if (c == null) setState(() => err = tr('Добавьте задачу: лёд, камни, замки, очки, цифру, кристаллы или бомбы', 'Add a goal: ice, stones, locks, points, a digit, gems or bombs', 'Тапшырма кошуңуз: муз, таштар, кулпулар, упай, цифра, кристаллдар же бомбалар'));
    return c;
  }

  void _tap(int i) {
    final k = d.portals.indexWhere((p) => p.contains(i));
    if (brush == -1) {
      if (k >= 0) {
        _change(() => d.portals.removeAt(k));
      } else if (portalFrom == i) {
        setState(() => portalFrom = -1);
      } else if (portalFrom >= 0) {
        final from = portalFrom;
        _change(() {
          d.portals.add([from, i]);
          for (final c in [from, i]) {
            if (d.cells[c] >= 6) d.cells[c] = 0; // a stone cannot stand on a portal
          }
          portalFrom = -1;
        });
      } else if (d.portals.length >= 3) {
        toast(tr('Не больше 3 порталов', 'No more than 3 portals', '3 порталдан ашпайт'));
      } else {
        setState(() => portalFrom = i);
      }
      return;
    }
    _change(() {
      if (brush >= 6 && k >= 0) d.portals.removeAt(k);
      d.cells[i] = d.cells[i] == brush ? 0 : brush;
    });
  }

  @override
  Widget build(BuildContext context) {
    watchPrefs(context);
    final th = baseTheme;
    final (lo, hi) = customLimits[d.rule]!;
    if (d.target < lo || d.target > hi) d.target = d.target.clamp(lo, hi);
    Widget label(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 0, 6),
          child: Text(s.toUpperCase(), style: nunito(12, weight: 900, color: th.muted, spacing: 1.2)),
        );
    Widget box(Widget child) => Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
          decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: th.line, width: 2)),
          child: child,
        );
    Widget pm(String s, VoidCallback? f) => Chunky(
          onTap: f,
          face: th.bg,
          edge: th.line2,
          radius: 10,
          depth: 3,
          border: Border.all(color: th.line2, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text(s, style: nunito(20, weight: 900, color: th.ink)),
        );
    Widget step(String name, int value, int min, int max, int by, void Function(int) set, {String? shown}) => box(Row(children: [
          Expanded(child: Text(name, style: nunito(15.5, weight: 800, color: th.ink))),
          pm('−', value > min ? () => _change(() => set((value - by).clamp(min, max))) : null),
          SizedBox(width: 64, child: Text(shown ?? '$value', textAlign: TextAlign.center, style: nunito(16, weight: 900, color: th.ink))),
          pm('+', value < max ? () => _change(() => set((value + by).clamp(min, max))) : null),
        ]));
    final off = tr('нет', 'off', 'жок');
    final brushes = [
      (tr('❄ Лёд', '❄ Ice', '❄ Муз'), 1),
      (tr('❄ Толстый', '❄ Thick', '❄ Калың'), 2),
      (tr('🪨 Камень', '🪨 Stone', '🪨 Таш'), 6),
      (tr('🪨 Крепкий', '🪨 Hard', '🪨 Бекем'), 7),
      (tr('🔒 Замок', '🔒 Lock', '🔒 Кулпу'), 3),
      (tr('🌀 Портал', '🌀 Portal', '🌀 Портал'), -1),
      (tr('✕ Стереть', '✕ Erase', '✕ Өчүрүү'), 0),
    ];
    Widget cell(int i) {
      final v = d.cells[i], k = d.portals.indexWhere((p) => p.contains(i));
      final ring = k >= 0 ? portalColors[k] : i == portalFrom ? th.muted : null;
      final bg = v >= 6
          ? (v == 7 ? const Color(0xFF78716C) : const Color(0xFFA8A29E))
          : v % 3 == 2
              ? const Color(0xFF8FD3FF)
              : v % 3 == 1
                  ? const Color(0xFFCDEEFF)
                  : th.card;
      return GestureDetector(
        onTap: () => _tap(i),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: ring ?? (v % 3 == 2 && v < 6 ? const Color(0xFF3BA9E6) : th.line), width: ring != null ? 3 : 2),
          ),
          alignment: Alignment.center,
          child: v >= 3 && v < 6 ? const Text('🔒', style: TextStyle(fontSize: 15)) : null,
        ),
      );
    }

    return withBackdrop(
      th,
      Scaffold(
        backgroundColor: th.mesh != null ? Colors.transparent : th.bg,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 28), children: [
                Row(children: [
                  Chunky(
                    onTap: () => Navigator.of(context).maybePop(),
                    face: th.card,
                    edge: th.line,
                    radius: 14,
                    depth: 4,
                    padding: const EdgeInsets.all(10),
                    child: Icon(Icons.arrow_back_rounded, color: th.ink, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(tr('Конструктор', 'Constructor', 'Конструктор'), style: nunito(24, weight: 900, color: th.ink))),
                ]),
                const SizedBox(height: 6),
                Text(tr('Соберите уровень и отправьте другу код — он откроется и в приложении, и на сайте.', 'Build a level and send a friend its code — it opens in the app and on the website.', 'Деңгээл куруп, досуңузга кодун жөнөтүңүз — ал тиркемеде да, сайтта да ачылат.'),
                    style: nunito(14, weight: 600, color: bodyInk(th), height: 1.4)),
                label(tr('Правило', 'Rule', 'Эреже')),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: th.line, width: 2)),
                  child: Row(children: [
                    for (final r in Rule.values)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _change(() {
                            d.rule = r;
                            final (a, b) = customLimits[r]!;
                            d.target = ((a + b) / 2).round();
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: r == d.rule ? acc : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                            child: Text(rules[r]!.op, style: nunito(18, weight: 900, color: r == d.rule ? Colors.white : th.ink)),
                          ),
                        ),
                      ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                  child: Text('${ruleName(d.rule)}: ${ruleText(d.rule, d.target)}', style: nunito(13.5, weight: 700, color: th.muted, height: 1.35)),
                ),
                step(tr('Число', 'Number', 'Сан'), d.target, lo, hi, 1, (v) => d.target = v),
                step(tr('Ходов', 'Moves', 'Жүрүш'), d.moves, 5, 60, 1, (v) => d.moves = v),
                label(tr('Задачи', 'Goals', 'Тапшырмалар')),
                step(tr('Набрать очков', 'Score points', 'Упай топтоо'), d.score, 0, 25000, 500, (v) => d.score = v, shown: d.score > 0 ? grouped(d.score) : off),
                step(tr('Собрать цифру', 'Collect a digit', 'Цифра чогултуу'), d.dv, 0, 9, 1, (v) => d.dv = v, shown: d.dv > 0 ? '${d.dv}' : off),
                if (d.dv > 0) step(tr('Сколько раз', 'How many', 'Канча жолу'), d.dc, 1, 40, 1, (v) => d.dc = v),
                step(tr('Кристаллы', 'Gems', 'Кристаллдар'), d.gems, 0, 5, 1, (v) => d.gems = v, shown: d.gems > 0 ? '${d.gems}' : off),
                step(tr('Часовые бомбы', 'Time bombs', 'Сааттуу бомбалар'), d.bombs, 0, 3, 1, (v) => d.bombs = v, shown: d.bombs > 0 ? '${d.bombs}' : off),
                label(tr('Поле', 'Board', 'Талаа')),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Text(tr('Выберите кисть и нажимайте на клетки. Лёд, камни и замки сами становятся задачами.', 'Pick a brush and tap the cells. Ice, stones and locks become goals by themselves.', 'Щётканы тандап, уячаларды басыңыз. Муз, таштар жана кулпулар өзүнөн-өзү тапшырма болуп калат.'),
                      style: nunito(13.5, weight: 700, color: th.muted, height: 1.35)),
                ),
                Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                  for (final (name, v) in brushes)
                    GestureDetector(
                      onTap: () => setState(() {
                        brush = v;
                        portalFrom = -1;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: v == brush ? acc : th.line, width: v == brush ? 3 : 2)),
                        child: Text(name, style: nunito(13, weight: 900, color: th.ink)),
                      ),
                    ),
                ]),
                const SizedBox(height: 10),
                Center(
                  child: SizedBox(
                    width: 320,
                    child: GridView.count(
                      crossAxisCount: N,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      children: [for (var i = 0; i < N * N; i++) cell(i)],
                    ),
                  ),
                ),
                if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err, textAlign: TextAlign.center, style: nunito(14, weight: 800, color: acc))),
                const SizedBox(height: 14),
                BigButton(tr('Играть', 'Play', 'Ойноо'), () {
                  final c = _ready();
                  if (c != null) _play(c);
                }, th: th),
                Builder(
                  builder: (bctx) => Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(children: [
                      Expanded(
                        child: BigButton(tr('Поделиться', 'Share', 'Бөлүшүү'), () {
                          final c = _ready();
                          if (c != null) shareResult(bctx, _ctorShare(c));
                        }, ghost: true, small: true, th: th),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: BigButton(tr('Ввести код', 'Enter a code', 'Код киргизүү'), () async {
                          final r = await showCard(context, th, const CodeCard());
                          if (r == null || !mounted) return;
                          if (r.startsWith('edit:')) {
                            final L = decodeLevel(r.substring(5));
                            if (L != null) _change(() => d = Draft.fromLevel(L));
                          } else {
                            _play(r);
                          }
                        }, ghost: true, small: true, th: th),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 10),
                BigButton(tr('Очистить', 'Clear', 'Тазалоо'), () => _change(() {
                      d = Draft();
                      portalFrom = -1;
                    }), ghost: true, small: true, th: th),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// enter a code or a link: closes with the code to play, or 'edit:<code>' to open it in the constructor
class CodeCard extends StatefulWidget {
  const CodeCard({super.key});
  @override
  State<CodeCard> createState() => _CodeCardState();
}

class _CodeCardState extends State<CodeCard> {
  final c = TextEditingController();
  bool bad = false;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  String? _code() {
    final L = decodeLevel(c.text);
    if (L == null) {
      setState(() => bad = true);
      return null;
    }
    return encodeLevel(L);
  }

  @override
  Widget build(BuildContext context) {
    final th = baseTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Center(child: Text('🔑', style: TextStyle(fontSize: 44))),
      Padding(padding: const EdgeInsets.fromLTRB(0, 6, 0, 8), child: Text(tr('Ввести код', 'Enter a code', 'Код киргизүү'), textAlign: TextAlign.center, style: nunito(27, weight: 900, color: th.ink))),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(tr('Вставьте код уровня или ссылку на него.', 'Paste a level code or a link to it.', 'Деңгээлдин кодун же ага шилтемени коюңуз.'), textAlign: TextAlign.center, style: nunito(15, weight: 600, color: bodyInk(th))),
      ),
      TextField(
        controller: c,
        autocorrect: false,
        enableSuggestions: false,
        style: nunito(15, weight: 800, color: th.ink),
        cursorColor: acc,
        decoration: InputDecoration(
          hintText: tr('Код или ссылка', 'Code or link', 'Код же шилтеме'),
          hintStyle: nunito(15, weight: 700, color: th.muted),
          filled: true,
          fillColor: th.bg,
          suffixIcon: IconButton(
            tooltip: tr('Вставить', 'Paste', 'Коюу'),
            icon: Icon(Icons.content_paste_rounded, color: th.muted),
            onPressed: () async {
              final t = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
              if (t != null) setState(() => c.text = t.trim());
            },
          ),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: th.line, width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: acc, width: 2)),
        ),
      ),
      if (bad)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(tr('Код не подходит — проверьте, что он скопирован целиком', 'This code does not work — check it was copied in full', 'Код туура келбейт — толук көчүрүлгөнүн текшериңиз'),
              textAlign: TextAlign.center, style: nunito(14, weight: 700, color: acc)),
        ),
      const SizedBox(height: 14),
      BigButton(tr('Играть', 'Play', 'Ойноо'), () {
        final code = _code();
        if (code != null) Navigator.of(context).pop(code);
      }, th: th),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: BigButton(tr('Изменить', 'Edit', 'Өзгөртүү'), () {
            final code = _code();
            if (code != null) Navigator.of(context).pop('edit:$code');
          }, ghost: true, small: true, th: th),
        ),
        const SizedBox(width: 10),
        Expanded(child: BigButton(tr('Отмена', 'Cancel', 'Жокко чыгаруу'), () => Navigator.of(context).pop(), ghost: true, small: true, th: th)),
      ]),
    ]);
  }
}

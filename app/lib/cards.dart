// The cards that pop up over the game: chapter rules, level intro, win, lose, marathon and puzzle of the day.
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'logic.dart';
import 'save.dart';
import 'theme.dart';
import 'widgets.dart';

Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      pageBuilder: (_, _, _) => page,
      transitionDuration: const Duration(milliseconds: 280),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)), child: child),
      ),
    );

// shows a card; it closes with an action string such as 'next', 'again', 'map' (or null)
Future<String?> showCard(BuildContext context, ChapterTheme th, Widget body, {bool confetti = false}) => showGeneralDialog<String>(
      context: context,
      barrierDismissible: false,
      barrierColor: th.dark ? const Color(0xA605070E) : const Color(0x8C1F2433),
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (context, _, _) => SafeArea(
        child: Stack(children: [
          if (confetti) const Positioned.fill(child: Confetti()),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 390),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(26), boxShadow: [BoxShadow(color: th.line2, offset: const Offset(0, 6))]),
                    child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 26, 22, 20), child: DefaultTextStyle(style: nunito(15, color: th.ink), child: body)),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
      transitionBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: .85, end: 1.0).animate(CurvedAnimation(parent: a, curve: const Cubic(.3, 1.4, .5, 1))), child: child),
      ),
    );

Widget _kicker(String s, ChapterTheme th) => Text(s.toUpperCase(), textAlign: TextAlign.center, style: nunito(12, weight: 900, color: th.muted, spacing: 1.8));
Widget _h2(String s, ChapterTheme th) => Padding(padding: const EdgeInsets.fromLTRB(0, 4, 0, 12), child: Text(s, textAlign: TextAlign.center, style: nunito(27, weight: 900, color: th.ink, height: 1.15)));
Widget _p(String s, ChapterTheme th) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s, textAlign: TextAlign.center, style: nunito(15, weight: 600, color: th.dark ? const Color(0xFFC9CFDD) : const Color(0xFF4B5266), height: 1.5)));
Widget _gap([double h = 12]) => SizedBox(height: h);

Widget _row(Widget icon, String text, ChapterTheme th, {Color? bg, Color? border}) => Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(color: bg ?? th.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: border ?? th.line, width: 2)),
      child: Row(children: [icon, const SizedBox(width: 10), Expanded(child: Text(text, style: nunito(14.5, weight: 800, color: th.ink)))]),
    );

Widget _ruleBox(Level l, ChapterTheme th) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: th.line, width: 2)),
      child: Row(children: [
        Container(
          constraints: const BoxConstraints(minWidth: 48),
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: chunky(chColors[l.chapter], darker(chColors[l.chapter]), radius: 13),
          child: Text('${l.target}', style: nunito(22, weight: 900, color: chText(l.chapter))),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(rules[l.rule]!.text(l.target), style: nunito(15, weight: 800, color: th.ink))),
      ]),
    );

Widget _stats(List<(String, String)> items, ChapterTheme th) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        for (final (k, v) in items)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: th.line, width: 2)),
              child: Column(children: [
                Text(k.toUpperCase(), textAlign: TextAlign.center, style: nunito(10.5, weight: 900, color: th.muted, spacing: .6)),
                Text(v, style: nunito(21, weight: 900, color: th.ink)),
              ]),
            ),
          ),
      ]),
    );

Widget _stars(int s) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 14),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 1; i <= 3; i++)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 550 + i * 220),
            curve: Interval((i - 1) * .3, 1, curve: const Cubic(.3, 1.6, .5, 1)),
            builder: (_, v, child) => Transform.translate(
              offset: Offset(0, i == 2 ? -8 : 0),
              child: Transform.scale(scale: i <= s ? v : 1, child: Transform.rotate(angle: i <= s ? (1 - v) * -2 : 0, child: child)),
            ),
            child: Icon(Icons.star_rounded, size: i == 2 ? 70 : 56, color: i <= s ? gold : const Color(0xFFE4E7EF)),
          ),
      ]),
    );

Widget _actions(BuildContext context, List<(String, String, bool)> buttons, ChapterTheme th) => Column(children: [
      const SizedBox(height: 4),
      for (final (label, action, ghost) in buttons)
        Padding(padding: const EdgeInsets.only(top: 8), child: BigButton(label, () => Navigator.of(context).pop(action), ghost: ghost, th: th)),
    ]);

Widget _icon(int ci) => Center(child: Padding(padding: const EdgeInsets.only(bottom: 12), child: ChapterIcon(ci, 64)));

// ---------- the cards ----------
Widget introCard(BuildContext context, ChapterTheme th, Level l, Game g, {required bool chapterIntro, bool daily = false}) {
  final ch = chapters[l.chapter];
  final d = DateTime.now();
  final kicker = daily
      ? 'Задача дня · ${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}'
      : chapterIntro
          ? 'Новая глава · ${l.chapter + 1}'
          : 'Глава ${l.chapter + 1} · уровень ${l.k + 1} из 10';
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _icon(l.chapter),
    _kicker(kicker, th),
    _h2(chapterIntro ? ch.name : 'Уровень ${l.n}', th),
    if (chapterIntro) ...[Demo(l.chapter, th), _gap()],
    if (chapterIntro && l.chapter == 0) ...[
      _p('Проведите пальцем по соседним плиткам — по горизонтали, вертикали или диагонали. Отпустите, когда условие выполнено.', th),
      _p('Цепочка из 5+ плиток оставляет бомбу: возьмите её в цепочку, и она взорвёт всё вокруг. Плитки «×2» удваивают очки.', th),
    ],
    if (daily) _p('Одинаковое поле у всех игроков сегодня. Завтра — новая задача.', th),
    _ruleBox(l, th),
    for (final goal in g.goals()) _row(goalIcon(goal, 26), goalText(goal, long: true), th),
    _gap(6),
    Text.rich(TextSpan(text: 'Ходов на уровень: ', children: [TextSpan(text: '${l.moves}', style: nunito(15, weight: 900, color: th.ink))]), textAlign: TextAlign.center, style: nunito(15, weight: 600, color: th.muted)),
    _actions(context, [('Начать', 'go', false)], th),
  ]);
}

Widget rulesCard(BuildContext context, ChapterTheme th, int ci) {
  final l = levels.firstWhere((x) => x.chapter == ci);
  Widget tip(IconData i) => Container(width: 26, height: 26, decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(8), border: Border.all(color: th.line, width: 2)), child: Icon(i, size: 15, color: th.ink));
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _icon(ci),
    _kicker('Глава ${ci + 1} · правила', th),
    _h2(chapters[ci].name, th),
    Demo(ci, th),
    _gap(),
    _row(tip(Icons.open_with_rounded), 'Цепочку можно вести в 8 сторон, в том числе по диагонали. Провели лишнее — вернитесь назад.', th),
    _row(tip(Icons.local_fire_department_rounded), 'Цепочка из ${l.rule == Rule.prod ? 4 : 5}+ плиток оставляет бомбу — она взрывает всё вокруг.', th),
    _row(tip(Icons.gavel_rounded), 'Молоток и «Перемешать» — по одному на уровень, ход не тратят.', th),
    _actions(context, [('Понятно', 'ok', false)], th),
  ]);
}

Widget marathonIntro(ChapterTheme th) => Builder(
      builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 64, height: 64, margin: const EdgeInsets.only(bottom: 12), decoration: chunky(acc, accD, radius: 20), alignment: Alignment.center, child: Text('∞', style: nunito(32, weight: 900, color: Colors.white)))),
        _kicker('Особый режим', th),
        _h2('Марафон', th),
        _p('30 ходов, правило — сумма. После каждой цепочки цель меняется на новое число от 10 до 16. Целей нет: набирайте как можно больше очков.', th),
        _p('Длинные цепочки, бомбы и плитки «×2» — ваш путь к рекорду.', th),
        _stats([('Ходов', '30'), ('Рекорд', '${save.marathon}')], th),
        _actions(context, [('Начать', 'go', false)], th),
      ]),
    );

Widget winCard(BuildContext context, ChapterTheme th, Level l, Game g, {required bool chapterDone}) {
  final s = g.stars(), last = l.n == levels.length;
  const titles = ['Пройдено!', 'Хорошо!', 'Отлично!', 'Великолепно!'];
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _kicker('Уровень ${l.n}', th),
    _h2(last ? 'Игра пройдена!' : chapterDone ? 'Глава «${chapters[l.chapter].name}» пройдена!' : titles[s], th),
    _stars(s),
    _stats([('Очки', '${g.score}'), ('Ходов осталось', '${g.moves}'), ('Рекорд', '${save.best['${l.n}'] ?? g.score}')], th),
    if (s < 3) Text('Три звезды — если останется хотя бы 30% ходов.', textAlign: TextAlign.center, style: nunito(14, weight: 600, color: th.muted)),
    _actions(context, [if (!last) ('Дальше →', 'next', false), ('Ещё раз', 'again', true), ('К уровням', 'map', true)], th),
  ]);
}

Widget loseCard(BuildContext context, ChapterTheme th, Level l, Game g) {
  final boom = g.boom;
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _kicker('Уровень ${l.n}', th),
    _h2(boom ? 'Бомба взорвалась!' : 'Ходы закончились', th),
    _p(boom ? 'Счётчик часовой бомбы дошёл до нуля. Убирайте плитки с таймером раньше — особенно красные.' : 'Совсем чуть-чуть не хватило — попробуйте ещё раз.', th),
    for (final goal in g.goals())
      _row(
        goalIcon(goal, 26),
        goalText(goal, long: true).replaceAll(RegExp(r'\s\(\d+\)$'), '') + (goal.done ? ' ✓' : ' — ${goal.counts ? 'осталось ${goal.left}' : '${goal.have} из ${goal.need}'}'),
        th,
        bg: goal.done ? (th.dark ? ok.withValues(alpha: .18) : const Color(0xFFE3F8EC)) : (th.dark ? acc.withValues(alpha: .16) : const Color(0xFFFFF0EC)),
        border: goal.done ? ok : (th.dark ? acc.withValues(alpha: .5) : const Color(0xFFFFC2B5)),
      ),
    _gap(4),
    Text('Совет: длинные цепочки дают бомбы, а молоток выручает в трудную минуту.', textAlign: TextAlign.center, style: nunito(14, weight: 600, color: th.muted)),
    _actions(context, [('Ещё раз', 'again', false), ('К уровням', 'map', true)], th),
  ]);
}

Widget marathonEnd(BuildContext context, ChapterTheme th, int score, int other, bool record) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: Container(width: 64, height: 64, margin: const EdgeInsets.only(bottom: 12), decoration: chunky(acc, accD, radius: 20), alignment: Alignment.center, child: Text('∞', style: nunito(32, weight: 900, color: Colors.white)))),
      _kicker('Марафон окончен', th),
      _h2(record ? 'Новый рекорд!' : 'Ходы закончились', th),
      _stats([('Очки', '$score'), (record ? 'Прошлый рекорд' : 'Рекорд', '$other')], th),
      Text(record ? 'Попробуйте побить его ещё раз.' : 'До рекорда не хватило ${other - score} очков.', textAlign: TextAlign.center, style: nunito(14, weight: 600, color: th.muted)),
      _actions(context, [('Ещё раз', 'again', false), ('В меню', 'menu', true)], th),
    ]);

Widget dailyWinCard(BuildContext context, ChapterTheme th, Game g) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _kicker('Задача дня', th),
      _h2('Решено!', th),
      _stars(g.stars()),
      _stats([('Очки', '${g.score}'), ('Ходов осталось', '${g.moves}'), ('Решено дней', '${save.daily.length}')], th),
      Text('Новая задача появится завтра.', textAlign: TextAlign.center, style: nunito(14, weight: 600, color: th.muted)),
      _actions(context, [('В меню', 'menu', false)], th),
    ]);

// ---------- confetti over a win ----------
class Confetti extends StatefulWidget {
  const Confetti({super.key});
  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..forward();
  final rnd = math.Random();
  late final bits = List.generate(90, (i) => (x: rnd.nextDouble(), dx: rnd.nextDouble() * 200 - 100, rot: rnd.nextDouble() * 18 - 9, delay: rnd.nextDouble() * .12, speed: .45 + rnd.nextDouble() * .45, round: i % 3 == 0, color: const [acc, gold, ok, Color(0xFF1E9BE8), gemC, Color(0xFFE8559E)][i % 6]));
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(
          builder: (context, box) => AnimatedBuilder(
            animation: c,
            builder: (_, _) => Stack(children: [
              for (final b in bits)
                if (c.value > b.delay)
                  Positioned(
                    left: b.x * box.maxWidth + b.dx * ((c.value - b.delay) / b.speed).clamp(0, 1),
                    top: -20 + (box.maxHeight + 40) * ((c.value - b.delay) / b.speed).clamp(0, 1),
                    child: Transform.rotate(
                      angle: b.rot * (c.value - b.delay),
                      child: Container(width: 10, height: 14, decoration: BoxDecoration(color: b.color, borderRadius: BorderRadius.circular(b.round ? 7 : 2))),
                    ),
                  ),
            ]),
          ),
        ),
      );
}

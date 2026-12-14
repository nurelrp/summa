// The cards that pop up over the game: chapter rules, level intro, win, lose, marathon, endless, puzzle of the day,
// settings, today's tasks and achievements. Also the toasts and sharing; the leaderboard is in leaderboard.dart.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'cloud.dart';
import 'logic.dart';
import 'reminder.dart';
import 'progress.dart';
import 'save.dart';
import 'sound.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

part 'account.dart';
part 'leaderboard.dart';
part 'update.dart';

final navKey = GlobalKey<NavigatorState>();

Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      pageBuilder: (_, _, _) => page,
      transitionDuration: const Duration(milliseconds: 280),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)), child: child),
      ),
    );

ChapterTheme _live(ChapterTheme th) => th.ci < 0 ? baseTheme : themeOf(th.ci);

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
                  child: Builder(builder: (context) {
                    watchPrefs(context); // the settings card changes the theme while it is open
                    final t = _live(th);
                    return Container(
                      decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(26), boxShadow: [BoxShadow(color: t.line2, offset: const Offset(0, 6))]),
                      child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 26, 22, 20), child: DefaultTextStyle(style: nunito(15, color: t.ink), child: body)),
                    );
                  }),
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

// ---------- toasts: drawn above everything, cards included; important ones wait their turn ----------
class _Toaster {
  final text = ValueNotifier<String?>(null);
  final _queue = <(String, bool)>[];
  OverlayEntry? _entry;
  Timer? _timer;
  bool _important = false;

  void show(String s, {bool important = false}) {
    if (text.value != null && _important) {
      if (!important) _queue.removeWhere((q) => !q.$2);
      _queue.add((s, important));
      return;
    }
    _show(s, important);
  }

  void _show(String s, bool important) {
    final overlay = navKey.currentState?.overlay;
    if (overlay == null) return;
    _entry?.remove();
    _entry = OverlayEntry(builder: (_) => _ToastView(text));
    overlay.insert(_entry!); // on top of any card that is open now
    _important = important;
    text.value = s;
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: important ? 2300 : 1500), () {
      text.value = null;
      if (_queue.isNotEmpty) {
        final (q, imp) = _queue.removeAt(0);
        _timer = Timer(const Duration(milliseconds: 220), () => _show(q, imp));
      }
    });
  }

  void clear() {
    _queue.clear();
    _timer?.cancel();
    text.value = null;
  }
}

final toaster = _Toaster();
void toast(String s, {bool important = false}) => toaster.show(s, important: important);

class _ToastView extends StatelessWidget {
  final ValueNotifier<String?> text;
  const _ToastView(this.text);
  @override
  Widget build(BuildContext context) => Positioned(
        top: MediaQuery.of(context).padding.top + 10,
        left: 16,
        right: 16,
        child: IgnorePointer(
          child: ValueListenableBuilder<String?>(
            valueListenable: text,
            builder: (_, s, _) => AnimatedOpacity(
              opacity: s == null ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0B0E16) : const Color(0xFF1F2433),
                    borderRadius: BorderRadius.circular(14),
                    border: isDark ? Border.all(color: const Color(0xFF3A4257), width: 1.5) : null,
                    boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4))],
                  ),
                  child: Text(s ?? '', textAlign: TextAlign.center, style: nunito(15, weight: 900, color: Colors.white).copyWith(decoration: TextDecoration.none)),
                ),
              ),
            ),
          ),
        ),
      );
}

void showToasts(Reporter r) {
  for (final t in r.toasts) {
    if (t.startsWith('🏆')) sfx.ach();
    toast(t, important: true);
  }
  r.toasts.clear();
}

// ---------- sharing ----------
Future<void> shareResult(BuildContext context, String text) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  // counted on the tap: the share sheet may stay open for a long time
  final r = Reporter()..shared();
  r.check();
  save.store();
  showToasts(r);
  try {
    await SharePlus.instance.share(ShareParams(text: text, sharePositionOrigin: origin, mailToFallbackEnabled: false, downloadFallbackEnabled: false));
  } catch (_) {
    // no share sheet (a desktop browser): copy the text instead
    try {
      await Clipboard.setData(ClipboardData(text: text));
      toast(tr('Скопировано — отправьте другу', 'Copied — send it to a friend', 'Көчүрүлдү — досуңузга жөнөтүңүз'));
    } catch (_) {/* no clipboard either */}
  }
}

class ShareButton extends StatelessWidget {
  final String text;
  final ChapterTheme th;
  const ShareButton(this.text, this.th, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SizedBox(
          width: double.infinity,
          child: Builder(
            builder: (bctx) => Chunky(
              onTap: () => shareResult(bctx, text),
              face: const Color(0xFF1E9BE8),
              edge: const Color(0xFF1577B5),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.share_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(tr('Поделиться', 'Share', 'Бөлүшүү').toUpperCase(), style: nunito(17, weight: 900, color: Colors.white, spacing: .6)),
              ]),
            ),
          ),
        ),
      );
}

// ---------- pieces ----------
Widget _kicker(String s, ChapterTheme th) => Text(s.toUpperCase(), textAlign: TextAlign.center, style: nunito(12, weight: 900, color: th.muted, spacing: 1.8));
Widget _h2(String s, ChapterTheme th) => Padding(padding: const EdgeInsets.fromLTRB(0, 4, 0, 12), child: Text(s, textAlign: TextAlign.center, style: nunito(27, weight: 900, color: th.ink, height: 1.15)));
Widget _p(String s, ChapterTheme th) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s, textAlign: TextAlign.center, style: nunito(15, weight: 600, color: bodyInk(th), height: 1.5)));
Widget _note(String s, ChapterTheme th) => Text(s, textAlign: TextAlign.center, style: nunito(14, weight: 600, color: th.muted));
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
        Expanded(child: Text(ruleText(l.rule, l.target), style: nunito(15, weight: 800, color: th.ink))),
      ]),
    );

Widget _stats(List<(String, String)> items, ChapterTheme th) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (k, v) in items)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: th.line, width: 2)),
                child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(k.toUpperCase(), textAlign: TextAlign.center, style: nunito(10.5, weight: 900, color: th.muted, spacing: .6)),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: nunito(21, weight: 900, color: th.ink))),
                ]),
              ),
            ),
        ]),
      ),
    );

Widget _stars(int s, ChapterTheme th) => Padding(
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
            child: Icon(Icons.star_rounded, size: i == 2 ? 70 : 56, color: i <= s ? gold : th.line2),
          ),
      ]),
    );

// the first button is the main one; the others are drawn as plain buttons, two in a row
Widget _actions(BuildContext context, List<(String, String)> buttons, ChapterTheme th, {String? share, (String, int)? post}) {
  Widget b((String, String) x, {bool ghost = true}) => BigButton(x.$1, () => Navigator.of(context).pop(x.$2), ghost: ghost, th: th, small: ghost);
  final rest = buttons.skip(1).toList();
  return Column(children: [
    const SizedBox(height: 4),
    Padding(padding: const EdgeInsets.only(top: 8), child: b(buttons.first, ghost: false)),
    if (share != null) ShareButton(share, th),
    if (rest.length == 2)
      Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [Expanded(child: b(rest[0])), const SizedBox(width: 10), Expanded(child: b(rest[1]))]))
    else
      for (final x in rest) Padding(padding: const EdgeInsets.only(top: 10), child: b(x)),
    if (post != null) PostButton(post.$1, post.$2, th),
  ]);
}

Widget _icon(int ci) => Center(child: Padding(padding: const EdgeInsets.only(bottom: 12), child: ChapterIcon(ci, 64)));
Widget _modeIcon(String s, Color face, Color edge, {double size = 32}) => Center(
    child: Container(width: 64, height: 64, margin: const EdgeInsets.only(bottom: 12), decoration: chunky(face, edge, radius: 20), alignment: Alignment.center, child: Text(s, style: nunito(size, weight: 900, color: Colors.white))));

String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
String _movesLeft() => tr('Ходов осталось', 'Moves left', 'Калган жүрүштөр');

// ---------- the cards ----------
Widget introCard(BuildContext context, ChapterTheme th, Level l, Game g, {required bool chapterIntro, bool daily = false, bool custom = false}) {
  final kicker = custom
      ? tr('Уровень из конструктора', 'Constructor level', 'Конструктордогу деңгээл')
      : daily
      ? '${tr('Задача дня', 'Daily puzzle', 'Күндүн тапшырмасы')} · ${_date(DateTime.now())}'
      : chapterIntro
          ? tr('Новая глава · ${l.chapter + 1}', 'New chapter · ${l.chapter + 1}', 'Жаңы бөлүм · ${l.chapter + 1}')
          : tr('Глава ${l.chapter + 1} · уровень ${l.k + 1} из 10', 'Chapter ${l.chapter + 1} · level ${l.k + 1} of 10', '${l.chapter + 1}-бөлүм · ${l.k + 1}/10-деңгээл');
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _icon(l.chapter),
    _kicker(kicker, th),
    _h2(chapterIntro ? chName(l.chapter) : custom ? tr('Свой уровень', 'Custom level', 'Өз деңгээлиңиз') : tr('Уровень ${l.n}', 'Level ${l.n}', '${l.n}-деңгээл'), th),
    if (chapterIntro) ...[Demo(l.chapter, th), _gap()],
    if (chapterIntro && l.chapter == 0) ...[
      _p(tr('Проведите пальцем по соседним плиткам — по горизонтали, вертикали или диагонали. Отпустите, когда условие выполнено.',
          'Slide your finger over neighbouring tiles — across, down or diagonally. Let go when the rule is met.', 'Манжаңызды коңшу плиткалардын үстүнөн жүргүзүңүз — туурасынан, тигинен же кыйгачынан. Шарт аткарылганда коё бериңиз.'), th),
      _p(tr('Цепочка из 5+ плиток оставляет бомбу: возьмите её в цепочку, и она взорвёт всё вокруг. Плитки «×2» удваивают очки.',
          'A chain of 5+ tiles leaves a bomb: take it into a chain and it blows up everything around. «×2» tiles double the points.', '5+ плиткадан турган чынжыр бомба калтырат: аны чынжырга алыңыз, ал айланасындагынын баарын жардырат. «×2» плиткалары упайды эки эсе көбөйтөт.'), th),
    ],
    if (daily) _p(tr('Одинаковое поле у всех игроков сегодня. Завтра — новая задача.', 'Everyone gets the same board today. A new puzzle tomorrow.', 'Бүгүн бардык оюнчулардын талаасы бирдей. Эртең — жаңы тапшырма.'), th),
    _ruleBox(l, th),
    for (final goal in g.goals()) _row(goalIcon(goal, 26), goalText(goal, long: true), th),
    _gap(6),
    Text.rich(TextSpan(text: tr('Ходов на уровень: ', 'Moves for the level: ', 'Деңгээлге жүрүш: '), children: [TextSpan(text: '${l.moves}', style: nunito(15, weight: 900, color: th.ink))]),
        textAlign: TextAlign.center, style: nunito(15, weight: 600, color: th.muted)),
    _actions(context, [(tr('Начать', 'Start', 'Баштоо'), 'go')], th),
  ]);
}

Widget rulesCard(BuildContext context, ChapterTheme th, int ci) {
  final l = levels.firstWhere((x) => x.chapter == ci);
  Widget tip(IconData i) => Container(width: 26, height: 26, decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(8), border: Border.all(color: th.line, width: 2)), child: Icon(i, size: 15, color: th.ink));
  final bombLen = l.rule == Rule.prod || l.rule == Rule.div ? 4 : 5;
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _icon(ci),
    _kicker(tr('Глава ${ci + 1} · правила', 'Chapter ${ci + 1} · rules', '${ci + 1}-бөлүм · эрежелер'), th),
    _h2(chName(ci), th),
    Demo(ci, th),
    _gap(),
    _row(tip(Icons.open_with_rounded), tr('Цепочку можно вести в 8 сторон, в том числе по диагонали. Провели лишнее — вернитесь назад.', 'A chain can go in 8 directions, diagonals included. Went too far? Go back.', 'Чынжырды 8 тарапка, анын ичинде кыйгачынан жүргүзсө болот. Ашыкча кетсеңиз — артка кайтыңыз.'), th),
    _row(tip(Icons.local_fire_department_rounded), tr('Цепочка из $bombLen+ плиток оставляет бомбу — она взрывает всё вокруг.', 'A chain of $bombLen+ tiles leaves a bomb — it blows up everything around.', '$bombLen+ плиткадан турган чынжыр бомба калтырат — ал айланасындагынын баарын жардырат.'), th),
    _row(tip(Icons.gavel_rounded), tr('Молоток, «Перемешать» и «Отменить ход» — по одному на уровень, ход не тратят.', 'Hammer, Shuffle and Undo — one of each per level, they cost no move.', 'Балка, «Аралаштыруу» жана «Жүрүштү жокко чыгаруу» — деңгээлге бирден, жүрүш коротпойт.'), th),
    _actions(context, [(tr('Понятно', 'Got it', 'Түшүндүм'), 'ok')], th),
  ]);
}

Widget marathonIntro(ChapterTheme th) => Builder(
      builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _modeIcon('∞', acc, accD),
        _kicker(tr('Особый режим', 'Special mode', 'Өзгөчө режим'), th),
        _h2(tr('Марафон', 'Marathon', 'Марафон'), th),
        _p(tr('30 ходов, правило — сумма. После каждой цепочки цель меняется на новое число от 10 до 16. Целей нет: набирайте как можно больше очков.',
            '30 moves, the rule is the sum. After every chain the target changes to a new number from 10 to 16. No goals: score as much as you can.', '30 жүрүш, эреже — сумма. Ар бир чынжырдан кийин максат 10дон 16га чейинки жаңы санга өзгөрөт. Максаттар жок: мүмкүн болушунча көп упай топтоңуз.'), th),
        _p(tr('Длинные цепочки, бомбы и плитки «×2» — ваш путь к рекорду.', 'Long chains, bombs and «×2» tiles are your way to a record.', 'Узун чынжырлар, бомбалар жана «×2» плиткалары — рекордго жол.'), th),
        _stats([(tr('Ходов', 'Moves', 'Жүрүш'), '30'), (tr('Рекорд', 'Record', 'Рекорд'), '${save.marathon}')], th),
        _actions(context, [(tr('Начать', 'Start', 'Баштоо'), 'go')], th),
      ]),
    );

Widget endlessIntro(ChapterTheme th) => Builder(
      builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _modeIcon('🧘', const Color(0xFF14B8A6), const Color(0xFF0C8A7C), size: 30),
        _kicker(tr('Особый режим', 'Special mode', 'Өзгөчө режим'), th),
        _h2(tr('Бесконечная игра', 'Endless', 'Чексиз оюн'), th),
        _p(tr('Играйте сколько хотите: ходы не кончаются. Каждые 10 цепочек цель становится больше. Лучший результат сохраняется.',
            'Play as long as you like: the moves never run out. Every 10 chains the target grows. Your best score is saved.', 'Каалашыңызча ойноңуз: жүрүштөр түгөнбөйт. Ар бир 10 чынжырдан кийин максат чоңоёт. Эң жакшы натыйжа сакталат.'), th),
        _stats([(tr('Рекорд', 'Record', 'Рекорд'), '${save.endless}'), (tr('Цепочек за игру', 'Chains in a game', 'Оюндагы чынжырлар'), '${save.endlessChains}')], th),
        _actions(context, [(tr('Начать', 'Start', 'Баштоо'), 'go')], th, share: save.endless > 0 ? shareEndless(save.endless) : null),
      ]),
    );

// "🪙 +15" under the result
Widget coinsLine(int n, ChapterTheme th) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(tr('🪙 +$n', '🪙 +$n', '🪙 +$n'), textAlign: TextAlign.center, style: nunito(17, weight: 900, color: th.dark ? gold : const Color(0xFFC48A00))),
    );

Widget winCard(BuildContext context, ChapterTheme th, Level l, Game g, {required bool chapterDone, required String share, int coins = 0}) {
  final s = g.stars(), last = l.n == levels.length;
  final titles = [tr('Пройдено!', 'Done!', 'Өттүңүз!'), tr('Хорошо!', 'Good!', 'Жакшы!'), tr('Отлично!', 'Great!', 'Эң сонун!'), tr('Великолепно!', 'Superb!', 'Укмуштуудай!')];
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _kicker(tr('Уровень ${l.n}', 'Level ${l.n}', '${l.n}-деңгээл'), th),
    _h2(last ? tr('Игра пройдена!', 'You beat the game!', 'Оюн бүттү!') : chapterDone ? tr('Глава «${chName(l.chapter)}» пройдена!', 'Chapter «${chName(l.chapter)}» complete!', '«${chName(l.chapter)}» бөлүмү өтүлдү!') : titles[s], th),
    _stars(s, th),
    _stats([(tr('Очки', 'Points', 'Упай'), '${g.score}'), (_movesLeft(), '${g.moves}'), (tr('Рекорд', 'Record', 'Рекорд'), '${save.best['${l.n}'] ?? g.score}')], th),
    if (coins > 0) coinsLine(coins, th),
    if (s < 3) _note(tr('Три звезды — если останется хотя бы 30% ходов.', 'Three stars — if at least 30% of the moves are left.', 'Үч жылдыз — жүрүштөрдүн жок дегенде 30% калса.'), th),
    _actions(context, [if (!last) (tr('Дальше →', 'Next →', 'Андан ары →'), 'next') else (tr('К уровням', 'Levels', 'Деңгээлдерге'), 'map'), (tr('Ещё раз', 'Again', 'Дагы бир жолу'), 'again'), if (!last) (tr('К уровням', 'Levels', 'Деңгээлдерге'), 'map')], th, share: share),
  ]);
}

Widget loseCard(BuildContext context, ChapterTheme th, Level l, Game g) {
  final boom = g.boom;
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _kicker(l.custom ? tr('Свой уровень', 'Custom level', 'Өз деңгээлиңиз') : tr('Уровень ${l.n}', 'Level ${l.n}', '${l.n}-деңгээл'), th),
    _h2(boom ? tr('Бомба взорвалась!', 'The bomb went off!', 'Бомба жарылды!') : tr('Ходы закончились', 'Out of moves', 'Жүрүштөр бүттү'), th),
    _p(boom
        ? tr('Счётчик часовой бомбы дошёл до нуля. Убирайте плитки с таймером раньше — особенно красные.', 'A time bomb counter reached zero. Clear the tiles with a timer earlier — the red ones first.', 'Сааттуу бомбанын эсептегичи нөлгө жетти. Таймери бар плиткаларды эртерээк алыңыз — айрыкча кызылдарын.')
        : tr('Совсем чуть-чуть не хватило — попробуйте ещё раз.', 'So close — try again.', 'Бир аз гана жетпей калды — дагы аракет кылыңыз.'), th),
    for (final goal in g.goals())
      _row(
        goalIcon(goal, 26),
        goalText(goal, long: true).replaceAll(RegExp(r'\s\(\d+\)$'), '') +
            (goal.done ? ' ✓' : ' — ${goal.counts ? tr('осталось ${goal.left}', '${goal.left} left', '${goal.left} калды') : tr('${goal.have} из ${goal.need}', '${goal.have} of ${goal.need}', '${goal.have} / ${goal.need}')}'),
        th,
        bg: goal.done ? (th.dark ? ok.withValues(alpha: .18) : const Color(0xFFE3F8EC)) : (th.dark ? acc.withValues(alpha: .16) : const Color(0xFFFFF0EC)),
        border: goal.done ? ok : (th.dark ? acc.withValues(alpha: .5) : const Color(0xFFFFC2B5)),
      ),
    _gap(4),
    _note(tr('Совет: длинные цепочки дают бомбы, а молоток выручает в трудную минуту.', 'Tip: long chains make bombs, and the hammer helps in a tight spot.', 'Кеңеш: узун чынжырлар бомба берет, ал эми балка кыйын учурда жардам берет.'), th),
    _actions(context, [(tr('Ещё раз', 'Again', 'Дагы бир жолу'), 'again'), l.custom ? (tr('В конструктор', 'To the constructor', 'Конструкторго'), 'map') : (tr('К уровням', 'Levels', 'Деңгээлдерге'), 'map')], th),
  ]);
}

// a level from the constructor is cleared: no prizes, but a way to send it on
String shareCustom(String code, int stars, int score) => tr('Прошёл уровень из конструктора Numo: ${'⭐' * stars}, $score очков. Попробуй: $siteUrl/#lvl=$code',
    'I beat a Numo constructor level: ${'⭐' * stars}, $score points. Try it: $siteUrl/#lvl=$code', 'Numo конструкторундагы деңгээлди өттүм: ${'⭐' * stars}, $score упай. Сен да аракет кылып көр: $siteUrl/#lvl=$code');

Widget customWinCard(BuildContext context, ChapterTheme th, Game g, {required String share}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _kicker(tr('Свой уровень', 'Custom level', 'Өз деңгээлиңиз'), th),
      _h2(tr('Уровень пройден!', 'Level cleared!', 'Деңгээл өтүлдү!'), th),
      _stars(g.stars(), th),
      _stats([(tr('Очки', 'Points', 'Упай'), '${g.score}'), (_movesLeft(), '${g.moves}')], th),
      _note(tr('За уровни из конструктора не дают звёзд и монет — это игра с друзьями.', 'Constructor levels give no stars or coins — they are for playing with friends.', 'Конструктордогу деңгээлдер үчүн жылдыз жана тыйын берилбейт — бул достор менен оюн.'), th),
      _actions(context, [(tr('Ещё раз', 'Again', 'Дагы бир жолу'), 'again'), (tr('В конструктор', 'To the constructor', 'Конструкторго'), 'edit'), (tr('В меню', 'Menu', 'Менюга'), 'menu')], th, share: share),
    ]);

Widget marathonEnd(BuildContext context, ChapterTheme th, int score, int other, bool record, {int coins = 0}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _modeIcon('∞', acc, accD),
      _kicker(tr('Марафон окончен', 'Marathon over', 'Марафон бүттү'), th),
      _h2(record ? tr('Новый рекорд!', 'New record!', 'Жаңы рекорд!') : tr('Ходы закончились', 'Out of moves', 'Жүрүштөр бүттү'), th),
      _stats([(tr('Очки', 'Points', 'Упай'), '$score'), (record ? tr('Прошлый рекорд', 'Last record', 'Мурунку рекорд') : tr('Рекорд', 'Record', 'Рекорд'), '$other')], th),
      if (coins > 0) coinsLine(coins, th),
      _note(record ? tr('Попробуйте побить его ещё раз.', 'Try to beat it again.', 'Аны дагы бир жолу жаңылап көрүңүз.') : tr('До рекорда не хватило ${count(other - score, 'очка', 'очков', 'очков', 'point', 'points', 'упай')}.', '${count(other - score, '', '', '', 'point', 'points', 'упай')} short of the record.', 'Рекордго ${other - score} упай жетпей калды.'), th),
      _actions(context, [(tr('Ещё раз', 'Again', 'Дагы бир жолу'), 'again'), (tr('В меню', 'Menu', 'Менюга'), 'menu')], th, share: shareMarathon(score), post: ('marathon', score)),
    ]);

Widget dailyWinCard(BuildContext context, ChapterTheme th, Game g, {required String share, int coins = 0}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _kicker(tr('Задача дня', 'Daily puzzle', 'Күндүн тапшырмасы'), th),
      _h2(tr('Решено!', 'Solved!', 'Чечилди!'), th),
      _stars(g.stars(), th),
      _stats([(tr('Очки', 'Points', 'Упай'), '${g.score}'), (_movesLeft(), '${g.moves}'), (tr('Серия', 'Streak', 'Катар'), '🔥 ${save.liveStreak}')], th),
      if (coins > 0) coinsLine(coins, th),
      _note(
          '${tr('Дней подряд: ${save.liveStreak}, лучшая серия: ${save.streakBest}.', 'Days in a row: ${save.liveStreak}, best streak: ${save.streakBest}.', 'Катары менен күндөр: ${save.liveStreak}, эң узун катар: ${save.streakBest}.')}\n${tr('Новая задача появится завтра.', 'A new puzzle tomorrow.', 'Жаңы тапшырма эртең чыгат.')}',
          th),
      _actions(context, [(tr('В меню', 'Menu', 'Менюга'), 'menu')], th, share: share, post: ('daily', g.score)),
    ]);

// ---------- today's tasks ----------
Widget tasksCard(BuildContext context, ChapterTheme th) {
  freshDay();
  final list = todayTasks();
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _modeIcon('✅', ok, okD, size: 28),
    _kicker('${_date(DateTime.now())} · $tasksDone/3', th),
    _h2(tr('Задания на сегодня', 'Today\'s tasks', 'Бүгүнкү тапшырмалар'), th),
    for (var i = 0; i < 3; i++) _taskRow(list[i], save.missionsHave[i], th),
    _gap(4),
    _note(
        save.missionsClaimed
            ? tr('Награда получена: +1 подсказка ✓', 'Reward received: +1 hint ✓', 'Сыйлык алынды: +1 кеңеш ✓')
            : tr('Выполните все три — получите +1 подсказку. Завтра будут новые задания.', 'Complete all three to get +1 hint. New tasks tomorrow.', 'Үчөөнү тең аткарыңыз — +1 кеңеш аласыз. Эртең жаңы тапшырмалар болот.'),
        th),
    if (save.bonusHints > 0) ...[_gap(4), _note(tr('Бонусных подсказок: ${save.bonusHints}', 'Bonus hints: ${save.bonusHints}', 'Бонустук кеңештер: ${save.bonusHints}'), th)],
    _actions(context, [(tr('Понятно', 'Got it', 'Түшүндүм'), 'ok')], th),
  ]);
}

Widget _taskRow(Task t, int have, ChapterTheme th) {
  final done = have >= t.need;
  return Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    decoration: BoxDecoration(
      color: done ? (th.dark ? ok.withValues(alpha: .16) : const Color(0xFFE3F8EC)) : th.bg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: done ? ok : th.line, width: 2),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(t.text, style: nunito(14.5, weight: 800, color: th.ink))),
        const SizedBox(width: 8),
        Text(done ? '✓' : '${math.min(have, t.need)}/${t.need}', style: nunito(14.5, weight: 900, color: done ? (th.dark ? const Color(0xFF7BE3A8) : okD) : th.muted)),
      ]),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(value: (have / t.need).clamp(0, 1), minHeight: 8, backgroundColor: th.line, color: ok),
      ),
    ]),
  );
}

// ---------- achievements ----------
Widget achievementsCard(BuildContext context, ChapterTheme th) {
  final got = achList.where((a) => save.ach.containsKey(a.id)).length;
  const grey = ColorFilter.matrix([.33, .33, .33, 0, 0, .33, .33, .33, 0, 0, .33, .33, .33, 0, 0, 0, 0, 0, .35, 0]);
  Widget badge(Ach a) {
    final on = save.ach.containsKey(a.id);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      decoration: BoxDecoration(
        color: on ? (th.dark ? gold.withValues(alpha: .12) : const Color(0xFFFFF6DA)) : th.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: on ? gold : th.line, width: 2),
      ),
      child: Column(children: [
        on ? Text(a.emoji, style: const TextStyle(fontSize: 28)) : ColorFiltered(colorFilter: grey, child: Text(a.emoji, style: const TextStyle(fontSize: 28))),
        const SizedBox(height: 4),
        Text(a.title, textAlign: TextAlign.center, style: nunito(13.5, weight: 900, color: on ? th.ink : th.muted, height: 1.15)),
        const SizedBox(height: 3),
        Text(a.desc, textAlign: TextAlign.center, style: nunito(11.5, weight: 700, color: th.muted, height: 1.25)),
      ]),
    );
  }

  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _kicker(tr('$got из ${achList.length}', '$got of ${achList.length}', '$got / ${achList.length}'), th),
    _h2(tr('Достижения', 'Achievements', 'Жетишкендиктер'), th),
    for (var i = 0; i < achList.length; i += 2)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: badge(achList[i])),
            const SizedBox(width: 8),
            Expanded(child: i + 1 < achList.length ? badge(achList[i + 1]) : const SizedBox()),
          ]),
        ),
      ),
    _actions(context, [(tr('Закрыть', 'Close', 'Жабуу'), 'ok')], th),
  ]);
}

// ---------- settings: changes apply at once and are saved ----------
void applySettings() {
  sfx.on = save.sound;
  Sfx.vibrate = save.vibrate;
  music.on = save.music;
  music.sync();
  save.store();
  prefsTick.value++;
}

class SettingsCard extends StatefulWidget {
  final int ci; // the chapter whose colours the card uses, -1 in the menu
  const SettingsCard(this.ci, {super.key});
  @override
  State<SettingsCard> createState() => _SettingsCardState();
}

class _SettingsCardState extends State<SettingsCard> {
  void _set(VoidCallback f) {
    setState(f);
    applySettings();
  }

  @override
  Widget build(BuildContext context) {
    watchPrefs(context);
    final th = widget.ci < 0 ? baseTheme : themeOf(widget.ci);
    Widget toggle(IconData icon, String label, bool on, VoidCallback flip) => GestureDetector(
          onTap: flip,
          behavior: HitTestBehavior.opaque,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
            decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: th.line, width: 2)),
            child: Row(children: [
              Icon(icon, color: th.ink, size: 22),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: nunito(16, weight: 800, color: th.ink))),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 52,
                height: 30,
                padding: const EdgeInsets.all(3),
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(color: on ? ok : th.line2, borderRadius: BorderRadius.circular(99)),
                child: Container(width: 24, height: 24, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
              ),
            ]),
          ),
        );
    Widget choice(String label, List<(String, String?)> options, String? value, void Function(String?) pick) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(4, 4, 0, 6), child: Text(label.toUpperCase(), style: nunito(12, weight: 900, color: th.muted, spacing: 1.2))),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: th.line, width: 2)),
              child: Row(children: [
                for (final (text, v) in options)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => pick(v),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: v == value ? acc : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                        child: Text(text, maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: nunito(14.5, weight: 900, color: v == value ? Colors.white : th.ink)),
                      ),
                    ),
                  ),
              ]),
            ),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _h2(tr('Настройки', 'Settings', 'Жөндөөлөр'), th),
      toggle(Icons.volume_up_rounded, tr('Звуки', 'Sounds', 'Үндөр'), save.sound, () => _set(() {
            save.sound = !save.sound;
            if (save.sound) sfx.pick(3);
          })),
      toggle(Icons.music_note_rounded, tr('Музыка', 'Music', 'Музыка'), save.music, () => _set(() => save.music = !save.music)),
      toggle(Icons.vibration_rounded, tr('Вибрация', 'Vibration', 'Титирөө'), save.vibrate, () => _set(() {
            save.vibrate = !save.vibrate;
            if (save.vibrate) HapticFeedback.mediumImpact();
          })),
      _gap(4),
      choice(tr('Оформление', 'Style', 'Көрүнүш'), [(tr('Классика', 'Classic', 'Классика'), 'classic'), (tr('Яркое', 'Bright', 'Ачык'), 'bright')], save.look, (v) => _set(() => save.look = v!)),
      choice(tr('Тема', 'Theme', 'Тема'), [(tr('Авто', 'Auto', 'Авто'), 'auto'), (tr('Светлая', 'Light', 'Жарык'), 'light'), (tr('Тёмная', 'Dark', 'Караңгы'), 'dark')], save.theme, (v) => _set(() => save.theme = v!)),
      GestureDetector(
        onTap: () async {
          await showCard(context, th, AccountCard(th));
          if (mounted) setState(() {});
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
          decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: th.line, width: 2)),
          child: Row(children: [
            const Text('☁️', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(child: Text(tr('Аккаунт', 'Account', 'Аккаунт'), style: nunito(16, weight: 800, color: th.ink))),
            Flexible(child: Text(cloud.signedIn ? cloud.email : tr('войти', 'sign in', 'кирүү'), maxLines: 1, overflow: TextOverflow.ellipsis, style: nunito(14, weight: 700, color: th.muted))),
          ]),
        ),
      ),
      if (remindSupported) ...[
        toggle(Icons.notifications_active_rounded, tr('Напоминание вечером', 'Evening reminder', 'Кечки эскертүү'), save.remind, () async {
          final v = !save.remind;
          if (v && !await askReminderPermission()) {
            toast(tr('Разрешите уведомления для Numo в настройках телефона', 'Allow notifications for Numo in the phone settings', 'Телефондун жөндөөлөрүнөн Numo үчүн билдирмелерге уруксат бериңиз'), important: true);
            return;
          }
          _set(() => save.remind = v);
          planReminders();
        }),
        if (save.remind)
          Center(
            child: GestureDetector(
              onTap: () async {
                final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: save.remindAt ~/ 60, minute: save.remindAt % 60), helpText: tr('Во сколько напомнить?', 'When to remind you?', 'Саат канчада эскертейин?'));
                if (t == null) return;
                _set(() => save.remindAt = t.hour * 60 + t.minute);
                planReminders();
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                child: Text(tr('Каждый день в ${timeText(save.remindAt)}, если ещё не играли · изменить', 'Every day at ${timeText(save.remindAt)} unless you played · change', 'Күн сайын саат ${timeText(save.remindAt)}, эгер али ойной элек болсоңуз · өзгөртүү'),
                    textAlign: TextAlign.center, style: nunito(13.5, weight: 800, color: accentInk(th)).copyWith(decoration: TextDecoration.underline, decorationColor: accentInk(th))),
              ),
            ),
          ),
      ],
      choice(tr('Язык', 'Language', 'Тил'), [('Кыргызча', 'ky'), ('Русский', 'ru'), ('English', 'en')], lang, (v) => _set(() => save.lang = v)),
      Center(
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop('rules'),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(tr('Как играть', 'How to play', 'Кантип ойнойт'), style: nunito(15.5, weight: 900, color: accentInk(th)).copyWith(decoration: TextDecoration.underline, decorationColor: accentInk(th))),
          ),
        ),
      ),
      _actions(context, [(tr('Готово', 'Done', 'Даяр'), 'ok')], th),
    ]);
  }
}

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

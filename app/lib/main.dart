// Numo — a puzzle with digits: connect neighbouring tiles so the chain meets the level's rule.
// Flutter version of the web game (summa-ten.vercel.app).
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'cards.dart';
import 'cloud.dart';
import 'ctor.dart';
import 'game_screen.dart';
import 'logic.dart';
import 'progress.dart';
import 'reminder.dart';
import 'save.dart';
import 'shop.dart';
import 'sound.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await save.load();
  await cloud.load();
  sfx.on = save.sound;
  Sfx.vibrate = save.vibrate;
  music.on = save.music;
  runApp(const SummaApp());
}

class SummaApp extends StatefulWidget {
  const SummaApp({super.key});
  @override
  State<SummaApp> createState() => _SummaAppState();
}

class _SummaAppState extends State<SummaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    music.sync();
    planReminders();
    // a signed-in player gets the cloud copy joined in at start
    if (cloud.signedIn) cloud.sync(pullFirst: true).then((_) => prefsTick.value++, onError: (_) {/* offline: next time */});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // the music stops while the app is in the background
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    music.pause(state != AppLifecycleState.resumed);
    if (state == AppLifecycleState.paused) {
      cloud.flush(); // the last changes go to the cloud before the app sleeps
      planReminders(); // with today's game counted
    }
  }

  // "auto" theme follows the system
  @override
  void didChangePlatformBrightness() => prefsTick.value++;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: prefsTick,
        builder: (_, _, _) => MaterialApp(
          title: 'Numo',
          navigatorKey: navKey,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: isBright ? 'Manrope' : 'Nunito', scaffoldBackgroundColor: baseTheme.bg, colorScheme: ColorScheme.fromSeed(seedColor: acc, brightness: isDark ? Brightness.dark : Brightness.light)),
          // the web may only start audio after a tap, so every tap gives the music a chance to start
          builder: (_, child) => Listener(onPointerDown: (_) => music.sync(), child: PrefsScope(child: child!)),
          home: const MenuScreen(),
        ),
      );
}

// ---------- menu ----------
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});
  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> with SingleTickerProviderStateMixin {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => checkForUpdate(context));
  }

  late final bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  @override
  void dispose() {
    bob.dispose();
    super.dispose();
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(fadeRoute(page));
    if (mounted) setState(() {});
  }

  Future<void> _settings() async {
    final a = await showCard(context, baseTheme, const SettingsCard(-1));
    if (a == 'rules' && mounted) await showCard(context, baseTheme, rulesCard(context, baseTheme, 0));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    watchPrefs(context);
    final th = baseTheme;
    final total = save.totalStars, daily = save.daily[today()], streak = save.liveStreak;
    final letters = [('N', const Color(0xFF1E9BE8), const Color(0xFF1577B5)), ('u', const Color(0xFF3DB33D), const Color(0xFF2A8A2A)), ('m', gold, goldD), ('o', acc, accD)];
    final dailySub = daily != null ? tr('${'★' * daily} решена', '${'★' * daily} solved', '${'★' * daily} чечилди') : tr('уровень ${dailyLevel().n}', 'level ${dailyLevel().n}', '${dailyLevel().n}-деңгээл');
    return withBackdrop(th, Scaffold(
      backgroundColor: th.mesh != null ? Colors.transparent : th.bg,
      body: SafeArea(
        child: Stack(children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(children: [
                  const SizedBox(height: 44), // clear of the settings button when the menu scrolls
                  if (isBright)
                    Text('Numo', style: nunito(84, weight: 800, color: Colors.white, height: 1.05, spacing: -4).copyWith(shadows: const [Shadow(color: Color(0x4D50145A), blurRadius: 30, offset: Offset(0, 8))]))
                  else
                  AnimatedBuilder(
                    animation: bob,
                    builder: (_, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var i = 0; i < letters.length; i++)
                        Transform.translate(
                          offset: Offset(0, -7 * Curves.easeInOut.transform((((bob.value - i * .046) % 1) * 2 - 1).abs())),
                          child: Container(
                            width: 58,
                            height: 64,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            alignment: Alignment.center,
                            decoration: chunky(letters[i].$2, letters[i].$3, radius: 16, depth: 6),
                            child: Text(letters[i].$1, style: nunito(38, weight: 900, color: i == 2 ? const Color(0xFF5A3F00) : Colors.white, height: 1)),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  Text(tr('Головоломка, где цифры\nскладываются в цепочки', 'A puzzle where digits\nadd up into chains', 'Цифралар чынжырга\nкошулган баш катырма'), textAlign: TextAlign.center, style: nunito(18, weight: 700, color: onBg(th, th.muted), height: 1.45)),
                  const SizedBox(height: 22),
                  Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 9, children: [for (var i = 0; i < chapters.length; i++) ChapterIcon(i, 40)]),
                  const SizedBox(height: 26),
                  Chunky(
                    onTap: () => total > 0 ? _open(const MapScreen()) : _open(GameScreen(n: save.nextLevel)),
                    face: isBright ? (isDark ? Colors.white : navy) : acc,
                    edge: isBright ? navy : accD,
                    radius: isBright ? 22 : 18,
                    depth: 6,
                    padding: const EdgeInsets.symmetric(horizontal: 60, vertical: 18),
                    child: isBright
                        ? Text(total > 0 ? tr('Продолжить', 'Continue', 'Улантуу') : tr('Играть', 'Play', 'Ойноо'), style: nunito(21, weight: 800, color: isDark ? navy : Colors.white))
                        : Text(total > 0 ? tr('ПРОДОЛЖИТЬ', 'CONTINUE', 'УЛАНТУУ') : tr('ИГРАТЬ', 'PLAY', 'ОЙНОО'), style: nunito(21, weight: 900, color: Colors.white, spacing: 1)),
                  ),
                  const SizedBox(height: 18),
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                          child: _mode('📅', tr('Задача дня', 'Daily puzzle', 'Күндүн тапшырмасы'), dailySub, daily != null, () => _open(const GameScreen(mode: Mode.daily)),
                              extra: streak >= 2 ? tr('🔥 $streak дн. подряд', '🔥 $streak days in a row', '🔥 $streak күн катары менен') : null)),
                      const SizedBox(width: 10),
                      Expanded(child: _mode('∞', tr('Марафон', 'Marathon', 'Марафон'), save.marathon > 0 ? tr('рекорд ${save.marathon}', 'record ${save.marathon}', 'рекорд ${save.marathon}') : tr('30 ходов', '30 moves', '30 жүрүш'), false, () => _open(const GameScreen(mode: Mode.marathon)))),
                      const SizedBox(width: 10),
                      Expanded(child: _mode('🧘', tr('Бесконечная игра', 'Endless', 'Чексиз оюн'), save.endless > 0 ? tr('рекорд ${save.endless}', 'record ${save.endless}', 'рекорд ${save.endless}') : tr('без лимита ходов', 'no move limit', 'жүрүш чексиз'), false, () => _open(const GameScreen(mode: Mode.endless)))),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _wide('✅', tr('Задания на сегодня', 'Today\'s tasks', 'Бүгүнкү тапшырмалар'), '$tasksDone/3', tasksDone == 3, () async {
                      await showCard(context, th, tasksCard(context, th));
                      if (mounted) setState(() {});
                    })),
                    const SizedBox(width: 10),
                    Expanded(child: _wide('🏆', tr('Достижения', 'Achievements', 'Жетишкендиктер'), '${save.ach.length}/${achList.length}', false, () => showCard(context, th, achievementsCard(context, th)))),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: _wide('🪙', tr('Магазин', 'Shop', 'Дүкөн'), grouped(save.coins), false, () async {
                      await showCard(context, th, ShopCard(th));
                      if (mounted) setState(() {});
                    })),
                    const SizedBox(width: 10),
                    Expanded(child: _wide('📊', tr('Статистика', 'Statistics', 'Статистика'), tr('Ваши рекорды', 'Your records', 'Сиздин рекорддор'), false, () => showCard(context, th, statsCard(context, th)))),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: _wide('🛡️', tr('Лига недели', 'Weekly league', 'Жуманын лигасы'), save.week == weekStart() && save.weekPts > 0 ? tr('${grouped(save.weekPts)} очк. лиги', '${grouped(save.weekPts)} league pts', '${grouped(save.weekPts)} лига упайы') : tr('бронза, серебро, золото', 'bronze, silver, gold', 'коло, күмүш, алтын'), false, () async {
                      await showCard(context, th, LeagueCard(th));
                      if (mounted) setState(() {});
                    })),
                    const SizedBox(width: 10),
                    Expanded(child: _wide('🏅', tr('Рекорды', 'Leaderboard', 'Рекорддор'), tr('Марафон и другие', 'Marathon and more', 'Марафон жана башкалар'), false, () => showCard(context, th, LeaderboardCard(th: th)))),
                  ]),
                  const SizedBox(height: 10),
                  _wide('🛠️', tr('Конструктор уровней', 'Level constructor', 'Деңгээл конструктору'), tr('Соберите уровень и отправьте код', 'Build a level, send its code', 'Деңгээл куруп, кодун жөнөтүңүз'), false, () => _open(const ConstructorScreen())),
                  const SizedBox(height: 18),
                  if (total > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                      decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(99), border: Border.all(color: th.line, width: 2)),
                      child: Text(tr('★ $total из ${levels.length * 3}', '★ $total of ${levels.length * 3}', '★ $total / ${levels.length * 3}'), style: nunito(16, weight: 900, color: starInk(th))),
                    ),
                  const SizedBox(height: 14),
                  Text(tr('15 глав · 150 уровней · порталы, зеркала, часовые бомбы', '15 chapters · 150 levels · portals, mirrors, time bombs', '15 бөлүм · 150 деңгээл · порталдар, күзгүлөр, сааттуу бомбалар'), textAlign: TextAlign.center, style: nunito(14, weight: 600, color: onBg(th, th.muted))),
                ]),
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: 14,
            child: Chunky(
              onTap: _settings,
              face: th.card,
              edge: th.line,
              radius: 14,
              depth: 3,
              padding: const EdgeInsets.all(10),
              border: Border.all(color: th.line, width: 2),
              child: Icon(Icons.settings_rounded, color: th.ink, size: 22),
            ),
          ),
        ]),
      ),
    ));
  }

  Widget _mode(String icon, String title, String sub, bool done, VoidCallback onTap, {String? extra}) {
    final th = baseTheme;
    return Chunky(
      onTap: onTap,
      face: th.card,
      edge: done ? (th.dark ? okD : const Color(0xFFB9EAD0)) : th.line,
      radius: 18,
      depth: 5,
      border: Border.all(color: done ? ok : th.line, width: 2),
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
      child: Column(children: [
        Container(width: 38, height: 38, alignment: Alignment.center, decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(12)), child: Text(icon, style: nunito(20, weight: 900, color: th.ink))),
        const SizedBox(height: 4),
        // one word per line where needed, shrunk rather than broken mid-word
        FittedBox(fit: BoxFit.scaleDown, child: Text(title.replaceFirst(' ', '\n'), textAlign: TextAlign.center, style: nunito(14.5, weight: 900, color: th.ink, height: 1.15))),
        const Spacer(),
        const SizedBox(height: 2),
        Text(sub, textAlign: TextAlign.center, style: nunito(12, weight: 800, color: done ? (th.dark ? const Color(0xFF7BE3A8) : okD) : th.muted, height: 1.2)),
        if (extra != null) Text(extra, textAlign: TextAlign.center, style: nunito(11.5, weight: 900, color: th.dark ? const Color(0xFFFFA36B) : const Color(0xFFD9530F), height: 1.25)),
      ]),
    );
  }

  Widget _wide(String icon, String title, String value, bool done, VoidCallback onTap) {
    final th = baseTheme;
    return Chunky(
      onTap: onTap,
      face: th.card,
      edge: done ? (th.dark ? okD : const Color(0xFFB9EAD0)) : th.line,
      radius: 16,
      depth: 4,
      border: Border.all(color: done ? ok : th.line, width: 2),
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      child: Row(children: [
        Text(icon, style: const TextStyle(fontSize: 22)),
        const SizedBox(width: 9),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1, style: nunito(14, weight: 900, color: th.ink, height: 1.2))),
            Text(value, style: nunito(13, weight: 900, color: done ? (th.dark ? const Color(0xFF7BE3A8) : okD) : th.muted, height: 1.2)),
          ]),
        ),
      ]),
    );
  }
}

// ---------- level map ----------
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final scroll = ScrollController();
  final keys = List.generate(chapters.length, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ch = levels[save.nextLevel - 1].chapter;
      final ctx = keys[ch].currentContext;
      if (ctx != null && ch > 0) Scrollable.ensureVisible(ctx, alignment: .1);
    });
  }

  Future<void> _play(int n) async {
    await Navigator.of(context).push(fadeRoute(GameScreen(n: n)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    watchPrefs(context);
    final th = baseTheme;
    return withBackdrop(th, Scaffold(
      backgroundColor: th.mesh != null ? Colors.transparent : th.bg,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(children: [
              Chunky(
                onTap: () => Navigator.of(context).pop(),
                face: th.card,
                edge: th.line,
                radius: 14,
                depth: 3,
                padding: const EdgeInsets.all(11),
                border: Border.all(color: th.line, width: 2),
                child: Icon(Icons.arrow_back_rounded, color: th.ink, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(tr('Уровни', 'Levels', 'Деңгээлдер'), style: nunito(24, weight: 900, color: onBg(th, th.ink)))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(99), border: Border.all(color: th.line, width: 2)),
                child: Text('★ ${save.totalStars} / ${levels.length * 3}', style: nunito(15, weight: 900, color: starInk(th))),
              ),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(children: [for (var ci = 0; ci < chapters.length; ci++) _chapter(ci)]),
                ),
              ),
            ),
          ),
        ]),
      ),
    ));
  }

  Widget _chapter(int ci) {
    final th = themeOf(ci), color = chColors[ci], next = save.nextLevel;
    final lv = levels.where((l) => l.chapter == ci).toList();
    final got = lv.fold(0, (a, l) => a + save.starsOf(l.n)), done = lv.where((l) => save.starsOf(l.n) > 0).length;
    final link = accentInk(th);
    return Container(
      key: keys[ci],
      margin: const EdgeInsets.only(bottom: 16),
      decoration: isBright ? chunky(th.card, th.line, radius: 24, depth: 8) : BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(22), border: Border.all(color: th.line, width: 2), boxShadow: [BoxShadow(color: th.line, offset: const Offset(0, 4))]),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: PatternPainter(th.pattern, th.patternFade),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ChapterIcon(ci, 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('ГЛАВА ${ci + 1}', 'CHAPTER ${ci + 1}', '${ci + 1}-БӨЛҮМ'), style: nunito(12, weight: 800, color: th.muted, spacing: 1.2)),
                  Text(chName(ci), style: nunito(21, weight: 900, color: th.ink)),
                ]),
              ),
              Text('★ $got/30', style: nunito(16, weight: 900, color: starInk(th))),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: done / 10, minHeight: 10, backgroundColor: th.line, color: color),
            ),
            const SizedBox(height: 12),
            Text(chAbout(ci), style: nunito(14.5, weight: 600, color: th.muted, height: 1.45)),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => showCard(context, th, rulesCard(context, th, ci)),
              child: Text(tr('Как играть в этой главе?', 'How to play this chapter?', 'Бул бөлүмдө кантип ойнойт?'), style: nunito(14.5, weight: 900, color: link).copyWith(decoration: TextDecoration.underline, decorationColor: link)),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 5,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: .95,
              children: [for (final l in lv) _levelButton(l, th, color, next)],
            ),
          ]),
        ),
      ),
    );
  }

  Widget _levelButton(Level l, ChapterTheme th, Color color, int next) {
    final s = save.starsOf(l.n), isNext = l.n == next && s == 0;
    final face = s > 0 ? color : th.card, text = s > 0 ? chText(l.chapter) : isNext ? acc : th.ink;
    return Chunky(
      onTap: () => _play(l.n),
      face: face,
      edge: s > 0 ? darker(color) : isNext ? acc : th.line2,
      radius: 16,
      depth: 4,
      padding: EdgeInsets.zero,
      border: Border.all(color: s > 0 ? Colors.transparent : isNext ? acc : th.line2, width: 2),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${l.n}', style: nunito(20, weight: 900, color: text, height: 1.1)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 1; i <= 3; i++) Icon(Icons.star_rounded, size: 11, color: i <= s ? (s > 0 ? (l.chapter == 3 ? const Color(0xFF5A3F00) : Colors.white) : gold) : (s > 0 ? Colors.white.withValues(alpha: .45) : th.line2)),
          ]),
        ]),
      ),
    );
  }
}

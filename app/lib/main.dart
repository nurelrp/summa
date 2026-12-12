// «Сумма» — a puzzle with digits: connect neighbouring tiles so the chain meets the level's rule.
// Flutter version of the web game (summa-ten.vercel.app).
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'cards.dart';
import 'game_screen.dart';
import 'logic.dart';
import 'save.dart';
import 'sound.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await save.load();
  sfx.on = save.sound;
  runApp(const SummaApp());
}

class SummaApp extends StatelessWidget {
  const SummaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Сумма',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Nunito', scaffoldBackgroundColor: baseTheme.bg, colorScheme: ColorScheme.fromSeed(seedColor: acc)),
        home: const MenuScreen(),
      );
}

// ---------- menu ----------
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});
  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> with SingleTickerProviderStateMixin {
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

  @override
  Widget build(BuildContext context) {
    const th = baseTheme;
    final total = save.totalStars, daily = save.daily[today()];
    const letters = [('С', Color(0xFF1E9BE8), Color(0xFF1577B5)), ('у', Color(0xFF3DB33D), Color(0xFF2A8A2A)), ('м', gold, goldD), ('м', gemC, gemD), ('а', acc, accD)];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(children: [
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
                Text('Головоломка, где цифры\nскладываются в цепочки', textAlign: TextAlign.center, style: nunito(18, weight: 700, color: th.muted, height: 1.45)),
                const SizedBox(height: 24),
                Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [for (var i = 0; i < chapters.length; i++) ChapterIcon(i, 44)]),
                const SizedBox(height: 28),
                Chunky(
                  onTap: () => total > 0 ? _open(const MapScreen()) : _open(GameScreen(n: save.nextLevel)),
                  face: acc,
                  edge: accD,
                  radius: 18,
                  depth: 6,
                  padding: const EdgeInsets.symmetric(horizontal: 60, vertical: 18),
                  child: Text(total > 0 ? 'ПРОДОЛЖИТЬ' : 'ИГРАТЬ', style: nunito(21, weight: 900, color: Colors.white, spacing: 1)),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: _mode('📅', 'Задача дня', daily != null ? '${'★' * daily} решена' : 'уровень ${dailyLevel().n}', daily != null, () => _open(const GameScreen(mode: Mode.daily)))),
                  const SizedBox(width: 10),
                  Expanded(child: _mode('∞', 'Марафон', save.marathon > 0 ? 'рекорд ${save.marathon}' : '30 ходов', false, () => _open(const GameScreen(mode: Mode.marathon)))),
                ]),
                const SizedBox(height: 18),
                if (total > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                    decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(99), border: Border.all(color: th.line, width: 2)),
                    child: Text('★ $total из ${levels.length * 3}', style: nunito(16, weight: 900, color: const Color(0xFFC48A00))),
                  ),
                const SizedBox(height: 14),
                Text('10 глав · 100 уровней · замки, лесенки, часовые бомбы', textAlign: TextAlign.center, style: nunito(14, weight: 600, color: th.muted)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mode(String icon, String title, String sub, bool done, VoidCallback onTap) => Chunky(
        onTap: onTap,
        face: Colors.white,
        edge: done ? const Color(0xFFB9EAD0) : baseTheme.line,
        radius: 18,
        depth: 5,
        border: Border.all(color: done ? ok : baseTheme.line, width: 2),
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
        child: Column(children: [
          Container(width: 38, height: 38, alignment: Alignment.center, decoration: BoxDecoration(color: baseTheme.bg, borderRadius: BorderRadius.circular(12)), child: Text(icon, style: nunito(20, weight: 900, color: baseTheme.ink))),
          const SizedBox(height: 4),
          Text(title, style: nunito(16, weight: 900, color: baseTheme.ink)),
          Text(sub, style: nunito(12.5, weight: 800, color: done ? ok : baseTheme.muted)),
        ]),
      );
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
    const th = baseTheme;
    return Scaffold(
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
              Expanded(child: Text('Уровни', style: nunito(24, weight: 900, color: th.ink))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(99), border: Border.all(color: th.line, width: 2)),
                child: Text('★ ${save.totalStars} / ${levels.length * 3}', style: nunito(15, weight: 900, color: const Color(0xFFC48A00))),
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
    );
  }

  Widget _chapter(int ci) {
    final th = themes[ci], color = chColors[ci], next = save.nextLevel;
    final lv = levels.where((l) => l.chapter == ci).toList();
    final got = lv.fold(0, (a, l) => a + save.starsOf(l.n)), done = lv.where((l) => save.starsOf(l.n) > 0).length;
    final link = th.dark ? (ci == 9 ? gold : const Color(0xFFC3CADB)) : color;
    return Container(
      key: keys[ci],
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(22), border: Border.all(color: th.line, width: 2), boxShadow: [BoxShadow(color: th.line, offset: const Offset(0, 4))]),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: PatternPainter(th.pattern),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ChapterIcon(ci, 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ГЛАВА ${ci + 1}', style: nunito(12, weight: 800, color: th.muted, spacing: 1.2)),
                  Text(chapters[ci].name, style: nunito(21, weight: 900, color: th.ink)),
                ]),
              ),
              Text('★ $got/30', style: nunito(16, weight: 900, color: const Color(0xFFC48A00))),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: done / 10, minHeight: 10, backgroundColor: th.line, color: color),
            ),
            const SizedBox(height: 12),
            Text(chapters[ci].about, style: nunito(14.5, weight: 600, color: th.muted, height: 1.45)),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => showCard(context, th, rulesCard(context, th, ci)),
              child: Text('Как играть в этой главе?', style: nunito(14.5, weight: 900, color: link).copyWith(decoration: TextDecoration.underline, decorationColor: link)),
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

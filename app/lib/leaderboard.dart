// The leaderboard: the same Supabase table as the web version (supabase/schema.sql).
// Reading is open to everyone; a score can be added only for today, and the table checks its limits.
part of 'cards.dart';

const _lbUrl = 'https://fjlcgcxkbuggcvltvgcn.supabase.co/rest/v1/scores';
const _lbKey = 'sb_publishable_p96mfNW9ZhmDIvI-o-AnUQ_uJuk_hom'; // a public key: row level security guards the table
const lbModes = ['daily', 'marathon', 'endless'];
final _posted = <String>{}; // results already sent this session: no double posts

// the table counts days in Bishkek time
String bishkekDay() => DateTime.now().toUtc().add(const Duration(hours: 6)).toIso8601String().substring(0, 10);

String _lbTab(String m) => switch (m) {
  'daily' => tr('Задача дня', 'Daily', 'Күндүн тапшырмасы'),
  'marathon' => tr('Марафон', 'Marathon', 'Марафон'),
  _ => tr('Бесконечная', 'Endless', 'Чексиз'),
};

String _offline() => tr('Нет связи с таблицей рекордов — попробуйте позже', 'Cannot reach the leaderboard — try again later', 'Рекорддор таблицасы менен байланыш жок — кийинчерээк аракет кылыңыз');

// the top 20, one line per name with its best result
Future<List<(String, int)>> lbTop(String mode) async {
  var q = '?select=name,score&mode=eq.$mode&order=score.desc&limit=100';
  if (mode == 'daily') q += '&day=eq.${bishkekDay()}';
  final r = await http.get(Uri.parse(_lbUrl + q), headers: {'apikey': _lbKey}).timeout(const Duration(seconds: 12));
  if (r.statusCode != 200) throw Exception('leaderboard ${r.statusCode}');
  final best = <String, int>{};
  for (final x in jsonDecode(utf8.decode(r.bodyBytes)) as List) {
    best.putIfAbsent('${x['name']}', () => (x['score'] as num).toInt());
  }
  return [for (final e in best.entries.take(20)) (e.key, e.value)];
}

Future<void> postScore(BuildContext context, ChapterTheme th, String mode, int score) async {
  if (save.name.isEmpty) {
    final ok = await showCard(context, th, const NameCard());
    if (ok != 'ok' || !context.mounted) return;
  }
  final k = '$mode:$score';
  if (!_posted.contains(k)) {
    try {
      final r = await http
          .post(Uri.parse(_lbUrl), headers: {'apikey': _lbKey, 'Content-Type': 'application/json', 'Prefer': 'return=minimal'}, body: jsonEncode({'mode': mode, 'name': save.name, 'score': score}))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode >= 300) throw Exception('leaderboard ${r.statusCode}');
      _posted.add(k);
      toast(tr('🏅 Результат в таблице рекордов', '🏅 Your score is on the leaderboard', '🏅 Натыйжа рекорддор таблицасында'), important: true);
    } catch (_) {
      toast(_offline(), important: true);
      return;
    }
  }
  if (context.mounted) await showCard(context, th, LeaderboardCard(mode: mode, th: th));
}

// «В рекорды»: under the end cards; hides itself once the result is sent
class PostButton extends StatefulWidget {
  final String mode;
  final int score;
  final ChapterTheme th;
  const PostButton(this.mode, this.score, this.th, {super.key});
  @override
  State<PostButton> createState() => _PostButtonState();
}

class _PostButtonState extends State<PostButton> {
  bool sending = false;
  @override
  Widget build(BuildContext context) {
    if (widget.score <= 0 || _posted.contains('${widget.mode}:${widget.score}')) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: BigButton(
        '🏅 ${tr('В рекорды', 'Submit score', 'Рекорддорго')}',
        () async {
          if (sending) return;
          setState(() => sending = true);
          await postScore(context, widget.th, widget.mode, widget.score);
          if (mounted) setState(() => sending = false);
        },
        ghost: true,
        small: true,
        th: widget.th,
      ),
    );
  }
}

class NameCard extends StatefulWidget {
  const NameCard({super.key});
  @override
  State<NameCard> createState() => _NameCardState();
}

class _NameCardState extends State<NameCard> {
  late final c = TextEditingController(text: save.name);
  bool bad = false;

  void _ok() {
    final v = c.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (v.length < 2 || v.length > 16) return setState(() => bad = true);
    save.name = v;
    save.store();
    Navigator.of(context).pop('ok');
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = _live(baseTheme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _modeIcon('🏅', gold, const Color(0xFFD69E00), size: 30),
        _h2(tr('Ваше имя', 'Your name', 'Атыңыз'), th),
        _p(tr('Под этим именем результат появится в таблице рекордов. Его увидят все.', 'Your score appears on the leaderboard under this name. Everyone can see it.', 'Натыйжа рекорддор таблицасында ушул ат менен чыгат. Аны баары көрөт.'), th),
        TextField(
          controller: c,
          autofocus: true,
          maxLength: 16,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.nickname],
          onSubmitted: (_) => _ok(),
          style: nunito(18, weight: 800, color: th.ink),
          cursorColor: acc,
          decoration: InputDecoration(
            counterText: '',
            hintText: tr('Например, Нурэл', 'For example, Alex', 'Мисалы, Нурэл'),
            hintStyle: nunito(18, weight: 700, color: th.muted),
            filled: true,
            fillColor: th.bg,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: th.line, width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: acc, width: 2),
            ),
          ),
        ),
        if (bad)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              tr('Имя — от 2 до 16 символов', 'The name must be 2 to 16 characters', 'Ат — 2ден 16 белгиге чейин'),
              textAlign: TextAlign.center,
              style: nunito(14, weight: 700, color: acc),
            ),
          ),
        const SizedBox(height: 14),
        BigButton(tr('Готово', 'Done', 'Даяр'), _ok, th: th),
        const SizedBox(height: 10),
        BigButton(tr('Отмена', 'Cancel', 'Жокко чыгаруу'), () => Navigator.of(context).pop(), ghost: true, small: true, th: th),
      ],
    );
  }
}

class LeaderboardCard extends StatefulWidget {
  final String mode;
  final ChapterTheme th;
  const LeaderboardCard({super.key, this.mode = 'daily', required this.th});
  @override
  State<LeaderboardCard> createState() => _LeaderboardCardState();
}

class _LeaderboardCardState extends State<LeaderboardCard> {
  late String mode = widget.mode;
  List<(String, int)>? rows;
  bool failed = false;
  int ask = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final my = ++ask; // a later tab tap wins over a slow answer
    setState(() {
      rows = null;
      failed = false;
    });
    try {
      final r = await lbTop(mode);
      if (mounted && my == ask) setState(() => rows = r);
    } catch (_) {
      if (mounted && my == ask) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final th = _live(widget.th);
    Widget tab(String m) {
      final on = m == mode;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            onTap: () {
              if (on) return;
              mode = m;
              _load();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.all(3),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: on ? th.card : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                boxShadow: on ? [BoxShadow(color: th.line2, offset: const Offset(0, 2))] : null,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(_lbTab(m), maxLines: 1, style: nunito(13, weight: 900, color: on ? th.ink : th.muted)),
              ),
            ),
          ),
        ),
      );
    }

    Widget row(int i, String name, int score) {
      final me = name == save.name;
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: th.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: me ? acc : th.line, width: 2),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                i < 3 ? const ['🥇', '🥈', '🥉'][i] : '${i + 1}',
                textAlign: TextAlign.center,
                style: nunito(i < 3 ? 18 : 14, weight: 900, color: th.muted),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: nunito(15, weight: 800, color: th.ink),
              ),
            ),
            Text('$score', style: nunito(15, weight: 900, color: th.ink)),
          ],
        ),
      );
    }

    final body = failed
        ? _note(_offline(), th)
        : rows == null
        ? _note(tr('Загружаю…', 'Loading…', 'Жүктөлүүдө…'), th)
        : rows!.isEmpty
        ? _note(tr('Пока никого — будьте первым!', 'Nobody yet — be the first!', 'Азырынча эч ким жок — биринчи болуңуз!'), th)
        : Column(children: [for (var i = 0; i < rows!.length; i++) row(i, rows![i].$1, rows![i].$2)]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _modeIcon('🏅', gold, const Color(0xFFD69E00), size: 30),
        _h2(tr('Рекорды', 'Leaderboard', 'Рекорддор'), th),
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: th.bg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: th.line, width: 2),
          ),
          child: Row(children: [for (final m in lbModes) tab(m)]),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Center(child: body),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (save.name.isNotEmpty) Text('${tr('Вы', 'You', 'Сиз')}: ', style: nunito(14, weight: 600, color: th.muted)),
            if (save.name.isNotEmpty) Text('${save.name} · ', style: nunito(14, weight: 900, color: th.ink)),
            GestureDetector(
              onTap: () async {
                await showCard(context, th, const NameCard());
                if (mounted) setState(() {});
              },
              child: Text(
                save.name.isNotEmpty ? tr('изменить имя', 'change name', 'атты өзгөртүү') : tr('Указать имя', 'Set your name', 'Атыңызды жазуу'),
                style: nunito(14, weight: 800, color: accentInk(th)).copyWith(decoration: TextDecoration.underline, decorationColor: accentInk(th)),
              ),
            ),
          ],
        ),
        _actions(context, [(tr('Готово', 'Done', 'Даяр'), 'ok')], th),
      ],
    );
  }
}

// leaving endless mode: the result, with a way to put it on the leaderboard
Widget endlessEnd(BuildContext context, ChapterTheme th, int score, int chains, {int coins = 0}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    _modeIcon('🧘', const Color(0xFF14B8A6), const Color(0xFF0C8A7C), size: 30),
    _kicker(tr('Бесконечная игра', 'Endless', 'Чексиз оюн'), th),
    _h2(tr('Игра окончена', 'Game over', 'Оюн бүттү'), th),
    _stats([(tr('Очки', 'Points', 'Упай'), '$score'), (tr('Цепочек', 'Chains', 'Чынжырлар'), '$chains'), (tr('Рекорд', 'Record', 'Рекорд'), '${save.endless}')], th),
    if (coins > 0) coinsLine(coins, th),
    _actions(context, [(tr('В меню', 'Menu', 'Менюга'), 'menu'), (tr('Ещё раз', 'Again', 'Дагы бир жолу'), 'again')], th, share: score > 0 ? shareEndless(score) : null, post: ('endless', score)),
  ],
);

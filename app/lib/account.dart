// The account card (sign in, sign up, a new password, the cloud copy) and the weekly league table.
// The same texts and rules as the web version (ui.js, cloud.js).
part of 'cards.dart';

String cloudErrText(Object e) => switch (e is CloudError ? e.code : 'fail') {
  'badLogin' => tr('Неверная почта или пароль', 'Wrong e-mail or password', 'Почта же сырсөз туура эмес'),
  'taken' => tr('Эта почта уже зарегистрирована — войдите', 'This e-mail is already registered — sign in', 'Бул почта катталган — кириңиз'),
  'confirm' => tr('Подтвердите почту: откройте ссылку из письма', 'Confirm your e-mail: open the link we sent', 'Почтаңызды ырастаңыз: каттагы шилтемени ачыңыз'),
  'weakPass' => tr('Пароль — минимум 6 символов', 'The password needs 6+ characters', 'Сырсөз — жок дегенде 6 белги'),
  'badEmail' => tr('Проверьте адрес почты', 'Check the e-mail address', 'Почтанын дарегин текшериңиз'),
  'tooMany' => tr('Слишком много попыток, подождите минуту', 'Too many tries, wait a minute', 'Аракет өтө көп, бир мүнөт күтүңүз'),
  'offline' => tr('Нет связи — попробуйте позже', 'No connection — try later', 'Байланыш жок — кийинчерээк аракет кылыңыз'),
  _ => tr('Не получилось, попробуйте ещё раз', 'That did not work, try again', 'Болбой калды, дагы аракет кылыңыз'),
};

Widget _field(TextEditingController c, String hint, ChapterTheme th, {bool secret = false, TextInputType? type, Iterable<String>? fill, int? max}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: c,
        obscureText: secret,
        keyboardType: type,
        autofillHints: fill,
        maxLength: max,
        autocorrect: false,
        enableSuggestions: !secret,
        style: nunito(17, weight: 800, color: th.ink),
        cursorColor: acc,
        decoration: InputDecoration(
          counterText: '',
          hintText: hint,
          hintStyle: nunito(16, weight: 700, color: th.muted),
          filled: true,
          fillColor: th.bg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: th.line, width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: acc, width: 2)),
        ),
      ),
    );

Widget _link(String s, ChapterTheme th, VoidCallback onTap) => GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Text(s, style: nunito(14.5, weight: 800, color: accentInk(th)).copyWith(decoration: TextDecoration.underline, decorationColor: accentInk(th))),
      ),
    );

class AccountCard extends StatefulWidget {
  final ChapterTheme th;
  const AccountCard(this.th, {super.key});
  @override
  State<AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<AccountCard> {
  String mode = 'in'; // in | up | forgot | sent (a letter is on its way)
  String sentText = '', err = '';
  bool busy = false;
  final mail = TextEditingController(), pass = TextEditingController();
  late final nick = TextEditingController(text: save.name);

  @override
  void dispose() {
    mail.dispose();
    pass.dispose();
    nick.dispose();
    super.dispose();
  }

  void _go(String m) => setState(() {
        mode = m;
        err = '';
      });

  Future<void> _submit() async {
    if (busy) return;
    final m = mail.text.trim(), p = pass.text, name = nick.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    String? bad;
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(m)) {
      bad = cloudErrText(const CloudError('badEmail'));
    } else if (mode != 'forgot' && p.length < 6) {
      bad = cloudErrText(const CloudError('weakPass'));
    } else if (mode == 'up' && (name.length < 2 || name.length > 16)) {
      bad = tr('Имя — от 2 до 16 символов', 'The name must be 2 to 16 characters', 'Ат — 2ден 16 белгиге чейин');
    }
    if (bad != null) return setState(() => err = bad!);
    setState(() {
      busy = true;
      err = '';
    });
    try {
      if (mode == 'forgot') {
        await cloud.recover(m);
        return _sent(tr('Если такая почта есть, мы отправили на неё ссылку для нового пароля.', 'If this e-mail is registered, a link for a new password is on its way.', 'Мындай почта болсо, ага жаңы сырсөз үчүн шилтеме жөнөттүк.'));
      }
      if (mode == 'up') {
        save.name = name;
        save.store();
        if (!await cloud.signUp(m, p, name)) {
          return _sent(tr('Мы отправили письмо на $m. Откройте ссылку из него, потом войдите здесь с этой почтой и паролем.',
              'We sent an e-mail to $m. Open the link in it, then sign in here with this e-mail and password.', '$m дарегине кат жөнөттүк. Андагы шилтемени ачып, анан ушул жерге ошол почта жана сырсөз менен кириңиз.'));
        }
      } else {
        await cloud.signIn(m, p);
      }
      await cloud.sync(pullFirst: true);
      prefsTick.value++; // the cloud copy may bring other tile colours
      toast(tr('☁️ Вы вошли: прогресс сохраняется в облаке', '☁️ Signed in: your progress is kept in the cloud', '☁️ Сиз кирдиңиз: прогресс булутта сакталат'), important: true);
      if (mounted) Navigator.of(context).pop('in');
    } catch (e) {
      if (mounted) setState(() => err = cloudErrText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _sent(String text) => setState(() {
        mode = 'sent';
        sentText = text;
      });

  Future<void> _syncNow() async {
    setState(() => busy = true);
    try {
      await cloud.sync(pullFirst: true);
      prefsTick.value++;
      toast(tr('Синхронизировано', 'Synced', 'Шайкештештирилди'));
    } catch (e) {
      toast(cloudErrText(e));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final th = _live(widget.th);
    final icon = _modeIcon('☁️', const Color(0xFF0891B2), const Color(0xFF066A80), size: 30);
    if (cloud.signedIn) {
      final t = cloud.lastSync;
      final when = t == null ? null : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        icon,
        _h2(tr('Аккаунт', 'Account', 'Аккаунт'), th),
        _p(cloud.email, th),
        _p(when != null ? tr('Прогресс сохранён в облаке в $when.', 'Progress saved to the cloud at $when.', 'Прогресс булутта $when сакталды.') : tr('Прогресс сохраняется в облаке сам.', 'Your progress is saved to the cloud by itself.', 'Прогресс булутта өзү эле сакталат.'), th),
        Opacity(opacity: busy ? .5 : 1, child: BigButton(tr('Синхронизировать', 'Sync now', 'Шайкештештирүү'), busy ? () {} : _syncNow, th: th)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: BigButton(tr('Выйти', 'Sign out', 'Чыгуу'), () async {
              await cloud.signOut();
              toast(tr('Вы вышли из аккаунта', 'Signed out', 'Аккаунттан чыктыңыз'));
              if (mounted) setState(() {});
            }, ghost: true, small: true, th: th),
          ),
          const SizedBox(width: 10),
          Expanded(child: BigButton(tr('Готово', 'Done', 'Даяр'), () => Navigator.of(context).pop(), ghost: true, small: true, th: th)),
        ]),
      ]);
    }
    if (mode == 'sent') {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        icon,
        _h2(tr('Проверьте почту', 'Check your e-mail', 'Почтаңызды текшериңиз'), th),
        _p(sentText, th),
        BigButton(tr('Понятно', 'Got it', 'Түшүндүм'), () => _go('in'), th: th),
      ]);
    }
    final up = mode == 'up', forgot = mode == 'forgot';
    final title = forgot ? tr('Забыли пароль?', 'Forgot the password?', 'Сырсөздү унуттуңузбу?') : up ? tr('Создать аккаунт', 'Create an account', 'Аккаунт түзүү') : tr('Войти', 'Sign in', 'Кирүү');
    return AutofillGroup(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        icon,
        _h2(title, th),
        _p(
            forgot
                ? tr('Укажите почту — пришлём ссылку, чтобы задать новый пароль.', 'Enter your e-mail — we will send a link to set a new password.', 'Почтаңызды жазыңыз — жаңы сырсөз коюу үчүн шилтеме жөнөтөбүз.')
                : tr('Войдите, и прогресс будет храниться в облаке: его можно продолжить на другом телефоне или компьютере. Тот же аккаунт подходит для Mental Math.',
                    'Sign in and your progress is kept in the cloud: carry on on another phone or computer. The same account works in Mental Math.', 'Кириңиз, ошондо прогресс булутта сакталат: аны башка телефондон же компьютерден уланта аласыз. Ушул эле аккаунт Mental Math үчүн да жарайт.'),
            th),
        if (up) _field(nick, tr('Ваше имя', 'Your name', 'Атыңыз'), th, fill: const [AutofillHints.nickname], max: 16),
        _field(mail, tr('Почта', 'E-mail', 'Почта'), th, type: TextInputType.emailAddress, fill: const [AutofillHints.email]),
        if (!forgot) _field(pass, tr('Пароль (от 6 символов)', 'Password (6+ characters)', 'Сырсөз (6 белгиден)'), th, secret: true, fill: [up ? AutofillHints.newPassword : AutofillHints.password]),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(err, textAlign: TextAlign.center, style: nunito(14, weight: 700, color: acc))),
        const SizedBox(height: 4),
        Opacity(opacity: busy ? .5 : 1, child: BigButton(forgot ? tr('Прислать ссылку', 'Send the link', 'Шилтеме жөнөтүү') : title, busy ? () {} : _submit, th: th)),
        const SizedBox(height: 4),
        Wrap(alignment: WrapAlignment.center, children: [
          if (up || forgot) _link(tr('Уже есть аккаунт', 'I have an account', 'Аккаунтум бар'), th, () => _go('in')),
          if (!up && !forgot) _link(tr('Создать аккаунт', 'Create an account', 'Аккаунт түзүү'), th, () => _go('up')),
          if (!up && !forgot) _link(tr('Забыли пароль?', 'Forgot the password?', 'Сырсөздү унуттуңузбу?'), th, () => _go('forgot')),
        ]),
        const SizedBox(height: 6),
        BigButton(tr('Отмена', 'Cancel', 'Жокко чыгаруу'), () => Navigator.of(context).pop(), ghost: true, small: true, th: th),
      ]),
    );
  }
}

// ---------- the weekly league ----------
const leagueTiers = ['🥉', '🥈', '🥇'];
String leagueTierName(int t) => [tr('Бронзовая лига', 'Bronze league', 'Коло лига'), tr('Серебряная лига', 'Silver league', 'Күмүш лига'), tr('Золотая лига', 'Gold league', 'Алтын лига')][t];

int leagueDaysLeft() {
  final now = DateTime.now().toUtc().add(const Duration(hours: 6));
  return 7 - now.difference(DateTime.parse('${weekStart()}T00:00:00Z')).inDays;
}

class LeagueCard extends StatefulWidget {
  final ChapterTheme th;
  const LeagueCard(this.th, {super.key});
  @override
  State<LeagueCard> createState() => _LeagueCardState();
}

class _LeagueCardState extends State<LeagueCard> {
  int tier = 0;
  List<(String, String, int)>? rows;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      rows = null;
      failed = false;
    });
    try {
      if (cloud.signedIn) await cloud.sync().catchError((_) {/* show the table anyway */});
      final t = await cloud.myTier(), r = await cloud.league(t);
      if (mounted) {
        setState(() {
          tier = t;
          rows = r;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final th = _live(widget.th);
    final days = leagueDaysLeft();
    Widget table() {
      final r = rows!, n = r.length, me = cloud.userId;
      final up = math.min(3, (n / 3).ceil()), down = n >= 5 ? math.min(3, n ~/ 3) : 0;
      return Column(children: [
        for (var i = 0; i < n; i++)
          Builder(builder: (_) {
            final rise = i < up && tier < 2, fall = i >= n - down && tier > 0, mine = r[i].$1 == me;
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: rise ? ok.withValues(alpha: .14) : fall ? acc.withValues(alpha: .12) : th.bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: mine ? acc : rise ? ok : th.line, width: 2),
              ),
              child: Row(children: [
                SizedBox(width: 28, child: Text('${i + 1}', textAlign: TextAlign.center, style: nunito(14, weight: 900, color: th.muted))),
                const SizedBox(width: 8),
                Expanded(child: Text(r[i].$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: nunito(15, weight: 800, color: th.ink))),
                Text(grouped(r[i].$3), style: nunito(15, weight: 900, color: th.ink)),
              ]),
            );
          }),
        const SizedBox(height: 4),
        _note(tr('В конце недели лучшие (зелёные) поднимаются в лигу выше, последние (красные) опускаются.', 'At the end of the week the best (green) move up a league, the last (red) move down.', 'Жуманын аягында мыктылар (жашылдар) жогорку лигага көтөрүлөт, акыркылар (кызылдар) төмөндөйт.'), th),
      ]);
    }

    final body = failed
        ? _note(tr('Нет связи с таблицей рекордов — попробуйте позже', 'Cannot reach the leaderboard — try again later', 'Рекорддор таблицасы менен байланыш жок — кийинчерээк аракет кылыңыз'), th)
        : rows == null
        ? _note(tr('Загружаю…', 'Loading…', 'Жүктөлүүдө…'), th)
        : rows!.isEmpty
        ? _note(tr('Пока никого — будьте первым!', 'Nobody yet — be the first!', 'Азырынча эч ким жок — биринчи болуңуз!'), th)
        : table();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: Text(leagueTiers[tier], style: const TextStyle(fontSize: 44))),
      _kicker(tr('до конца недели: $days дн.', '$days ${days == 1 ? 'day' : 'days'} left this week', 'жуманын аягына чейин: $days күн'), th),
      _h2(leagueTierName(tier), th),
      _p(tr('Очки лиги дают за пройденные уровни, задачу дня, марафон и бесконечную игру. Неделя начинается в понедельник.',
          'League points come for levels won, the daily puzzle, the marathon and endless games. A week starts on Monday.', 'Лига упайлары өтүлгөн деңгээлдер, күндүн тапшырмасы, марафон жана чексиз оюн үчүн берилет. Жума дүйшөмбүдө башталат.'), th),
      ConstrainedBox(constraints: const BoxConstraints(minHeight: 60), child: Center(child: body)),
      const SizedBox(height: 12),
      if (!cloud.signedIn) ...[
        BigButton(tr('Войти', 'Sign in', 'Кирүү'), () async {
          await showCard(context, th, AccountCard(th));
          if (mounted) _load();
        }, th: th),
        const SizedBox(height: 10),
      ],
      BigButton(tr('Готово', 'Done', 'Даяр'), () => Navigator.of(context).pop(), ghost: true, small: true, th: th),
    ]);
  }
}

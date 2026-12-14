// Things that last between games: lifetime stats, achievements, today's tasks and the daily streak.
// Each report returns the toasts to show (already in the current language).
import 'logic.dart';
import 'save.dart';
import 'strings.dart';

class Ach {
  final String id, emoji, ru, en, ruDesc, enDesc, ky, kyDesc;
  const Ach(this.id, this.emoji, this.ru, this.en, this.ruDesc, this.enDesc, this.ky, this.kyDesc);
  String get title => tr(ru, en, ky);
  String get desc => tr(ruDesc, enDesc, kyDesc);
}

const achList = [
  Ach('first_win', '🎉', 'Первая победа', 'First win', 'Пройти любой уровень', 'Win any level', 'Биринчи жеңиш', 'Каалаган деңгээлди өтүү'),
  Ach('stars3', '⭐', 'Идеально', 'Perfect', 'Пройти уровень на 3 звезды', 'Win a level with 3 stars', 'Мыкты', 'Деңгээлди 3 жылдыз менен өтүү'),
  Ach('ch1', '🎓', 'Ученик', 'Student', 'Получить звёзды на всех уровнях главы 1', 'Get stars on every level of chapter 1', 'Окуучу', '1-бөлүмдүн бардык деңгээлдеринде жылдыз алуу'),
  Ach('ch5', '📚', 'Знаток', 'Expert', 'Получить звёзды на всех уровнях глав 1–5', 'Get stars on every level of chapters 1–5', 'Билерман', '1–5-бөлүмдөрдүн бардык деңгээлдеринде жылдыз алуу'),
  Ach('all', '👑', 'Мастер', 'Master', 'Пройти все 150 уровней', 'Win all 150 levels', 'Чебер', 'Бардык 150 деңгээлди өтүү'),
  Ach('chstars', '💯', 'Коллекционер', 'Collector', 'Собрать все 30 звёзд в любой главе', 'Collect all 30 stars in any chapter', 'Коллекционер', 'Каалаган бөлүмдө бардык 30 жылдызды чогултуу'),
  Ach('stars150', '🌟', '150 звёзд', '150 stars', 'Всего 150 звёзд', '150 stars in total', '150 жылдыз', 'Жалпы 150 жылдыз'),
  Ach('stars330', '🏆', 'Все звёзды', 'All the stars', 'Все 450 звёзд', 'All 450 stars', 'Бардык жылдыздар', 'Бардык 450 жылдыз'),
  Ach('chain7', '🔗', 'Длинная цепь', 'Long chain', 'Цепочка из 7+ плиток', 'A chain of 7+ tiles', 'Узун чынжыр', '7+ плиткадан чынжыр'),
  Ach('chain10', '🐍', 'Змея', 'Snake', 'Цепочка из 10+ плиток', 'A chain of 10+ tiles', 'Жылан', '10+ плиткадан чынжыр'),
  Ach('bomb1', '💥', 'Бабах!', 'Boom!', 'Взорвать бомбу', 'Blow up a bomb', 'Бум!', 'Бомба жардыруу'),
  Ach('bombs50', '🧨', 'Подрывник', 'Demolisher', 'Взорвать 50 бомб всего', 'Blow up 50 bombs in total', 'Жардыргыч', 'Жалпы 50 бомба жардыруу'),
  Ach('combo', '⚡', 'Цепная реакция', 'Chain reaction', 'Взорвать 2+ бомбы одним ходом', 'Blow up 2+ bombs in one move', 'Чынжырлуу реакция', 'Бир жүрүштө 2+ бомба жардыруу'),
  Ach('x2', '✖️', 'Удвоение', 'Double up', 'Цепочка с плиткой ×2', 'A chain with a ×2 tile', 'Эки эселөө', '×2 плиткасы бар чынжыр'),
  Ach('defuse10', '⏱️', 'Сапёр', 'Sapper', 'Обезвредить 10 часовых бомб', 'Defuse 10 time bombs', 'Сапёр', '10 сааттуу бомбаны зыянсыздандыруу'),
  Ach('ice100', '🧊', 'Ледокол', 'Icebreaker', 'Разбить 100 клеток льда', 'Crack 100 ice cells', 'Муз жаргыч', '100 муз уячасын талкалоо'),
  Ach('locks50', '🔓', 'Ключник', 'Keymaster', 'Открыть 50 замков', 'Open 50 locks', 'Ачкыччы', '50 кулпу ачуу'),
  Ach('gems20', '💎', 'Ювелир', 'Jeweller', 'Собрать 20 кристаллов', 'Collect 20 gems', 'Зергер', '20 кристалл чогултуу'),
  Ach('daily1', '📅', 'Задача дня', 'Daily puzzle', 'Решить задачу дня', 'Solve the daily puzzle', 'Күндүн тапшырмасы', 'Күндүн тапшырмасын чечүү'),
  Ach('streak7', '🔥', 'Неделя подряд', 'A week in a row', '7 дней подряд решать задачу дня', 'Solve the daily puzzle 7 days in a row', 'Бир жума катары менен', 'Күндүн тапшырмасын 7 күн катары менен чечүү'),
  Ach('streak30', '🗓️', 'Месяц подряд', 'A month in a row', '30 дней подряд', '30 days in a row', 'Бир ай катары менен', '30 күн катары менен'),
  Ach('marathon', '🏃', 'Марафонец', 'Marathoner', '10 000 очков в марафоне', '10 000 points in the marathon', 'Марафончу', 'Марафондо 10 000 упай'),
  Ach('endless50', '🧘', 'Без конца', 'Without end', '50 цепочек в бесконечной игре', '50 chains in one endless game', 'Чексиз', 'Чексиз оюнда 50 чынжыр'),
  Ach('nohelp', '💪', 'Сам справился', 'On my own', 'Пройти уровень из главы 6 или дальше без подсказок, отмены и бустеров', 'Win a level from chapter 6 on without hints, undo or boosters', 'Өзүм жасадым', '6-бөлүмдөн же андан кийинки деңгээлди кеңешсиз, жокко чыгарбай жана бустерсиз өтүү'),
  Ach('tasks', '✅', 'Исполнитель', 'Achiever', 'Выполнить все задания дня', 'Complete all of today\'s tasks', 'Аткаруучу', 'Күндүн бардык тапшырмаларын аткаруу'),
  Ach('share', '📣', 'Поделиться', 'Spread the word', 'Поделиться результатом', 'Share a result', 'Бөлүшүү', 'Натыйжа менен бөлүшүү'),
];

class Task {
  final String id, ru, en, ky;
  final int need;
  const Task(this.id, this.need, this.ru, this.en, this.ky);
  String get text => tr(ru, en, ky);
}

// the pool in a fixed order: the web version picks from the same list
const taskPool = [
  Task('chain6', 1, 'Соберите цепочку из 6+ плиток', 'Make a chain of 6+ tiles', '6+ плиткадан чынжыр чогултуңуз'),
  Task('bombs', 3, 'Взорвите 3 бомбы', 'Blow up 3 bombs', '3 бомба жардырыңыз'),
  Task('levels', 2, 'Пройдите 2 уровня', 'Win 2 levels', '2 деңгээл өтүңүз'),
  Task('stars3', 1, 'Пройдите уровень на 3 звезды', 'Win a level with 3 stars', 'Деңгээлди 3 жылдыз менен өтүңүз'),
  Task('nohint', 1, 'Пройдите уровень без подсказок', 'Win a level without hints', 'Деңгээлди кеңешсиз өтүңүз'),
  Task('score', 3000, 'Наберите 3000 очков за день', 'Score 3000 points today', 'Бир күндө 3000 упай топтоңуз'),
  Task('ice', 15, 'Разбейте 15 клеток льда', 'Crack 15 ice cells', '15 муз уячасын талкалаңыз'),
  Task('marathon', 1, 'Сыграйте марафон до конца', 'Play a marathon to the end', 'Марафонду аягына чейин ойноңуз'),
  Task('daily', 1, 'Решите задачу дня', 'Solve the daily puzzle', 'Күндүн тапшырмасын чечиңиз'),
  Task('x2', 1, 'Соберите цепочку с плиткой ×2', 'Make a chain with a ×2 tile', '×2 плиткасы бар чынжыр чогултуңуз'),
];

// today's three tasks: the same for every player on that date
List<Task> todayTasks([int? day]) {
  final R = rng((day ?? dayNum()) * 31 + 7), pool = List.generate(taskPool.length, (i) => i), out = <Task>[];
  for (var k = 0; k < 3; k++) {
    out.add(taskPool[pool.removeAt((R() * pool.length).floor())]);
  }
  return out;
}

void freshDay() {
  if (save.missionsDay == today()) return;
  save
    ..missionsDay = today()
    ..missionsHave = [0, 0, 0]
    ..missionsClaimed = false;
}

int get tasksDone {
  freshDay();
  final t = todayTasks();
  return [for (var i = 0; i < 3; i++) save.missionsHave[i] >= t[i].need].where((x) => x).length;
}

class Reporter {
  final toasts = <String>[];
  final _events = <String>{};

  void _task(String id, int amount) {
    if (amount <= 0) return;
    freshDay();
    final t = todayTasks();
    for (var i = 0; i < 3; i++) {
      if (t[i].id == id && save.missionsHave[i] < t[i].need) save.missionsHave[i] = (save.missionsHave[i] + amount).clamp(0, t[i].need);
    }
    if (!save.missionsClaimed && tasksDone == 3) {
      save
        ..missionsClaimed = true
        ..bonusHints += 1
        ..earn(20);
      toasts.add(tr('✅ Все задания выполнены! +1 подсказка', '✅ All tasks done! +1 hint', '✅ Бардык тапшырмалар аткарылды! +1 кеңеш'));
      _events.add('tasks');
    }
  }

  // every played chain (and the hammer, with len 0): counts what changed on the board
  void move({int len = 0, int blasts = 0, bool x2 = false, int ice = 0, int unlocked = 0, int gems = 0, int defused = 0, int gained = 0}) {
    if (len > 0) {
      save.addStat('chains', 1);
      if (len > save.stat('longest')) save.stats['longest'] = len;
      if (len >= 6) _task('chain6', 1);
    }
    save
      ..addStat('bombs', blasts)
      ..addStat('defused', defused)
      ..addStat('ice', ice)
      ..addStat('locks', unlocked)
      ..addStat('gems', gems);
    _task('bombs', blasts);
    _task('ice', ice);
    _task('score', gained);
    if (x2) {
      _task('x2', 1);
      _events.add('x2');
    }
    if (blasts >= 2) _events.add('combo');
  }

  void levelWin({required int stars, required bool noHints, required bool noHelp, required int chapter}) {
    save
      ..addStat('levelsWon', 1)
      ..addStat('w$chapter', 1);
    _task('levels', 1);
    if (stars == 3) _task('stars3', 1);
    if (noHints) _task('nohint', 1);
    if (noHelp && chapter >= 5) _events.add('nohelp');
  }

  void dailyWin() {
    _task('daily', 1);
    final t = today();
    if (save.streakLast == t) return;
    save.streakCount = save.streakLast == dayString(-1) ? save.streakCount + 1 : 1;
    save.streakLast = t;
    if (save.streakCount > save.streakBest) save.streakBest = save.streakCount;
    if (save.streakCount % 7 == 0) {
      save.bonusHints += 1;
      toasts.add(tr('🔥 ${save.streakCount} дней подряд! +1 подсказка', '🔥 ${save.streakCount} days in a row! +1 hint', '🔥 ${save.streakCount} күн катары менен! +1 кеңеш'));
    }
  }

  void marathonEnd() => _task('marathon', 1);
  void shared() => _events.add('share');

  // unlocks what is earned now; call after a report, then show toasts and store
  Reporter check() {
    bool allStars(int from, int to) => [for (var n = from; n <= to; n++) save.starsOf(n) > 0].every((x) => x);
    final total = save.totalStars;
    final earned = <String, bool>{
      'first_win': save.stars.values.any((s) => s > 0),
      'stars3': save.stars.values.any((s) => s >= 3),
      'ch1': allStars(1, 10),
      'ch5': allStars(1, 50),
      'all': allStars(1, levels.length),
      'chstars': [for (var c = 0; c < chapters.length; c++) [for (var k = 1; k <= 10; k++) save.starsOf(c * 10 + k)].fold(0, (a, b) => a + b) >= 30].any((x) => x),
      'stars150': total >= 150,
      'stars330': total >= levels.length * 3,
      'chain7': save.stat('longest') >= 7,
      'chain10': save.stat('longest') >= 10,
      'bomb1': save.stat('bombs') >= 1,
      'bombs50': save.stat('bombs') >= 50,
      'defuse10': save.stat('defused') >= 10,
      'ice100': save.stat('ice') >= 100,
      'locks50': save.stat('locks') >= 50,
      'gems20': save.stat('gems') >= 20,
      'daily1': save.daily.isNotEmpty,
      'streak7': save.streakBest >= 7,
      'streak30': save.streakBest >= 30,
      'marathon': save.marathon >= 10000,
      'endless50': save.endlessChains >= 50,
      for (final e in _events) e: true,
    };
    for (final a in achList) {
      if (earned[a.id] == true && !save.ach.containsKey(a.id)) {
        save.ach[a.id] = today();
        save.earn(10);
        toasts.add(tr('🏆 Достижение: ${a.ru}', '🏆 Achievement: ${a.en}', '🏆 Жетишкендик: ${a.title}'));
      }
    }
    _events.clear();
    return this;
  }
}

// ---------- share texts ----------
const siteUrl = 'https://summa-ten.vercel.app';

String _starsText(int s) => '⭐' * s;

String shareLevel(int n, int stars, int score, int seed) => tr(
      'Numo · уровень $n ${_starsText(stars)} · ${grouped(score)} очков\nСможете больше? $siteUrl/?c=$n-$seed-$score',
      'Numo · level $n ${_starsText(stars)} · ${grouped(score)} points\nCan you beat it? $siteUrl/?c=$n-$seed-$score', 'Numo · $n-деңгээл ${_starsText(stars)} · ${grouped(score)} упай\nМындан көп топтой аласызбы? $siteUrl/?c=$n-$seed-$score',
    );

String shareDaily(int n, int stars, int score, int seed, int streak) {
  final d = DateTime.now(), date = '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
  final fire = streak >= 2 ? tr(' · 🔥 $streak дн.', ' · 🔥 $streak days', ' · 🔥 $streak күн') : '';
  return tr(
    'Numo · задача дня $date ${_starsText(stars)} · ${grouped(score)} очков$fire\n$siteUrl/?c=$n-$seed-$score',
    'Numo · daily puzzle $date ${_starsText(stars)} · ${grouped(score)} points$fire\n$siteUrl/?c=$n-$seed-$score', 'Numo · күндүн тапшырмасы $date ${_starsText(stars)} · ${grouped(score)} упай$fire\n$siteUrl/?c=$n-$seed-$score',
  );
}

String shareMarathon(int score) => tr('Numo · марафон: ${grouped(score)} очков\n$siteUrl', 'Numo · marathon: ${grouped(score)} points\n$siteUrl', 'Numo · марафон: ${grouped(score)} упай\n$siteUrl');
String shareEndless(int score) => tr('Numo · бесконечная игра: ${grouped(score)} очков\n$siteUrl', 'Numo · endless: ${grouped(score)} points\n$siteUrl', 'Numo · чексиз оюн: ${grouped(score)} упай\n$siteUrl');

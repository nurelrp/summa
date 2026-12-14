// The shop (hints, hammers and tile colours bought with coins) and the player's statistics.
import 'package:material_ui/material_ui.dart';
import 'logic.dart';
import 'save.dart';
import 'sound.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

const _items = [('hint', '💡', 30), ('hammer', '🔨', 40)];
const _skinNames = {'classic': ('Классика', 'Classic', 'Классика'), 'pastel': ('Пастель', 'Pastel', 'Пастель'), 'neon': ('Неон', 'Neon', 'Неон'), 'night': ('Ночь', 'Night', 'Түн')};

Widget _box(ChapterTheme th, Widget child, {bool on = false}) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(color: th.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? ok : th.line, width: 2)),
      child: child,
    );

Widget _buy(ChapterTheme th, String label, VoidCallback? onTap, {bool ghost = false}) => Opacity(
      opacity: onTap == null ? .45 : 1,
      child: Chunky(
        onTap: onTap,
        face: ghost ? th.card : acc,
        edge: ghost ? th.line : accD,
        radius: 12,
        depth: 3,
        border: ghost ? Border.all(color: th.line, width: 2) : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(label, style: nunito(14, weight: 900, color: ghost ? th.ink : Colors.white)),
      ),
    );

class ShopCard extends StatefulWidget {
  final ChapterTheme th;
  const ShopCard(this.th, {super.key});
  @override
  State<ShopCard> createState() => _ShopCardState();
}

class _ShopCardState extends State<ShopCard> {
  void _spend(int price, VoidCallback then) {
    if (save.coins < price) return;
    setState(() {
      save.coins -= price;
      then();
      save.store();
    });
    sfx.ok(3);
    prefsTick.value++;
  }

  @override
  Widget build(BuildContext context) {
    final th = widget.th;
    final have = {'hint': save.bonusHints, 'hammer': save.bonusHammers};
    final names = {'hint': tr('Подсказка', 'Hint', 'Кеңеш'), 'hammer': tr('Молоток', 'Hammer', 'Балка')};
    final subs = {'hint': tr('Покажет цепочку на поле', 'Shows a chain on the board', 'Талаадагы чынжырды көрсөтөт'), 'hammer': tr('Разобьёт плитку или камень', 'Breaks a tile or a stone', 'Плитканы же ташты талкалайт')};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Center(child: Text('🪙', style: TextStyle(fontSize: 44))),
      Text(tr('🪙 ${grouped(save.coins)}', '🪙 ${grouped(save.coins)}', '🪙 ${grouped(save.coins)}'), textAlign: TextAlign.center, style: nunito(14, weight: 900, color: th.muted, spacing: 1)),
      Padding(padding: const EdgeInsets.fromLTRB(0, 2, 0, 6), child: Text(tr('Магазин', 'Shop', 'Дүкөн'), textAlign: TextAlign.center, style: nunito(27, weight: 900, color: th.ink))),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(tr('Монеты дают за новые звёзды, задачу дня, задания и достижения.', 'Coins come for new stars, the daily puzzle, tasks and achievements.', 'Тыйындар жаңы жылдыздар, күндүн тапшырмасы, тапшырмалар жана жетишкендиктер үчүн берилет.'),
            textAlign: TextAlign.center, style: nunito(14, weight: 600, color: bodyInk(th), height: 1.4)),
      ),
      for (final (id, emoji, price) in _items)
        _box(
          th,
          Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(names[id]!, style: nunito(16, weight: 900, color: th.ink)),
                Text('${subs[id]!} · ${tr('есть: ${have[id]}', 'you have ${have[id]}', 'бар: ${have[id]}')}', style: nunito(12.5, weight: 600, color: th.muted)),
              ]),
            ),
            _buy(th, '$price 🪙', save.coins >= price ? () => _spend(price, () => id == 'hint' ? save.bonusHints++ : save.bonusHammers++) : null),
          ]),
        ),
      Padding(padding: const EdgeInsets.fromLTRB(0, 8, 0, 8), child: Text(tr('Цвета плиток', 'Tile colours', 'Плиткалардын түсү'), style: nunito(17, weight: 900, color: th.ink))),
      for (final MapEntry(key: k, value: sk) in skins.entries)
        _box(
          th,
          on: save.skin == k,
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(_skinNames[k]!.$1, _skinNames[k]!.$2, _skinNames[k]!.$3), style: nunito(16, weight: 900, color: th.ink)),
                const SizedBox(height: 6),
                Wrap(spacing: 3, runSpacing: 3, children: [
                  for (var v = 1; v <= 9; v++)
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: sk.colors[v]!.$1, borderRadius: BorderRadius.circular(7), boxShadow: [BoxShadow(color: sk.colors[v]!.$2, offset: const Offset(0, 2))]),
                      child: Text('$v', style: nunito(12, weight: 900, color: sk.ink[v] ?? Colors.white)),
                    ),
                ]),
              ]),
            ),
            const SizedBox(width: 8),
            if (save.skin == k)
              _buy(th, tr('Выбрано', 'Chosen', 'Тандалды'), null, ghost: true)
            else if (save.skins.contains(k) || sk.price == 0)
              _buy(th, tr('Выбрать', 'Choose', 'Тандоо'), () => setState(() {
                    save.skin = k;
                    save.store();
                    prefsTick.value++;
                  }), ghost: true)
            else
              _buy(th, '${sk.price} 🪙', save.coins >= sk.price ? () => _spend(sk.price, () => save
                ..skins.add(k)
                ..skin = k) : null),
          ]),
        ),
      const SizedBox(height: 6),
      BigButton(tr('Готово', 'Done', 'Даяр'), () => Navigator.of(context).pop(), th: th, ghost: true, small: true),
    ]);
  }
}

Widget statsCard(BuildContext context, ChapterTheme th) {
  var fav = -1, favN = 0;
  for (var ci = 0; ci < chapters.length; ci++) {
    if (save.stat('w$ci') > favN) {
      favN = save.stat('w$ci');
      fav = ci;
    }
  }
  final rows = [
    (tr('Уровней сыграно', 'Levels played', 'Ойнолгон деңгээлдер'), grouped(save.stat('played'))),
    (tr('Уровней пройдено', 'Levels won', 'Өтүлгөн деңгээлдер'), grouped(save.stat('levelsWon'))),
    (tr('Звёзд', 'Stars', 'Жылдыздар'), '${save.totalStars} / ${levels.length * 3}'),
    (tr('Цепочек собрано', 'Chains made', 'Чогултулган чынжырлар'), grouped(save.stat('chains'))),
    (tr('Самая длинная цепочка', 'Longest chain', 'Эң узун чынжыр'), '${save.stat('longest')}'),
    (tr('Бомб взорвано', 'Bombs set off', 'Жардырылган бомбалар'), grouped(save.stat('bombs'))),
    (tr('Часовых бомб обезврежено', 'Time bombs defused', 'Зыянсыздандырылган сааттуу бомбалар'), grouped(save.stat('defused'))),
    (tr('Клеток льда разбито', 'Ice cells cracked', 'Талкаланган муз уячалары'), grouped(save.stat('ice'))),
    (tr('Замков открыто', 'Locks opened', 'Ачылган кулпулар'), grouped(save.stat('locks'))),
    (tr('Кристаллов собрано', 'Gems collected', 'Чогултулган кристаллдар'), grouped(save.stat('gems'))),
    (tr('Лучшая серия задач дня', 'Best daily streak', 'Күндүн тапшырмасынын эң узун катары'), '${save.streakBest}'),
    (tr('Рекорд марафона', 'Marathon record', 'Марафондун рекорду'), grouped(save.marathon)),
    (tr('Рекорд бесконечной игры', 'Endless record', 'Чексиз оюндун рекорду'), grouped(save.endless)),
    (tr('Монет заработано', 'Coins earned', 'Табылган тыйындар'), grouped(save.stat('coinsEarned'))),
  ];
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Center(child: Text('📊', style: TextStyle(fontSize: 44))),
    Padding(padding: const EdgeInsets.fromLTRB(0, 4, 0, 10), child: Text(tr('Статистика', 'Statistics', 'Статистика'), textAlign: TextAlign.center, style: nunito(27, weight: 900, color: th.ink))),
    if (fav >= 0)
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          ChapterIcon(fav, 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Любимая глава', 'Favourite chapter', 'Сүйүктүү бөлүм'), style: nunito(12.5, weight: 700, color: th.muted)),
              Text(chName(fav), style: nunito(18, weight: 900, color: th.ink)),
              Text(tr('побед: $favN', 'wins: $favN', 'жеңиш: $favN'), style: nunito(12.5, weight: 700, color: th.muted)),
            ]),
          ),
        ]),
      ),
    for (final (k, v) in rows)
      Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: th.line, width: 2))),
        child: Row(children: [
          Expanded(child: Text(k, style: nunito(14.5, weight: 700, color: th.muted))),
          Text(v, style: nunito(15.5, weight: 900, color: th.ink)),
        ]),
      ),
    const SizedBox(height: 12),
    BigButton(tr('Готово', 'Done', 'Даяр'), () => Navigator.of(context).pop(), th: th, ghost: true, small: true),
  ]);
}

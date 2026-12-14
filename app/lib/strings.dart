// Russian, English and Kyrgyz texts. Most strings sit next to the code as tr('русский', 'English', 'кыргызча'): the Kyrgyz one
// is required, so the app never mixes languages. The logic file keeps its Russian texts, the other versions live here.
import 'dart:ui' show PlatformDispatcher;
import 'logic.dart';
import 'save.dart';

// languages whose speakers usually read Russian better than English
const _ruLike = {'ru', 'kk', 'uz', 'be', 'uk', 'tg', 'hy', 'az'};

// the language shown: the player's choice, or Kyrgyz / Russian / English from the phone's language
String get lang {
  final l = save.lang;
  if (l != null) return l;
  final d = PlatformDispatcher.instance.locale.languageCode;
  return d == 'ky' ? 'ky' : _ruLike.contains(d) ? 'ru' : 'en';
}

bool get isEn => lang == 'en';
bool get isKy => lang == 'ky';

String tr(String ru, String en, String ky) => switch (lang) { 'en' => en, 'ky' => ky, _ => ru };

// Russian plural: 1 ход, 2 хода, 5 ходов
String ruPlural(int n, String one, String few, String many) {
  final a = n.abs() % 100, b = a % 10;
  if (a >= 11 && a <= 14) return many;
  if (b == 1) return one;
  if (b >= 2 && b <= 4) return few;
  return many;
}

// "5 ходов" / "5 moves" / "5 жүрүш" (Kyrgyz nouns keep one form after a number)
String count(int n, String one, String few, String many, String enOne, String enMany, String ky) =>
    '$n ${isEn ? (n == 1 ? enOne : enMany) : isKy ? ky : ruPlural(n, one, few, many)}';

// 12770 → "12 770"
String grouped(int n) {
  final s = '${n.abs()}', out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(' ');
    out.write(s[i]);
  }
  return out.toString();
}

const _chNamesEn = ['Sum', 'Ice', 'Stones', 'Product', 'Gems', 'Multiple', 'Locks', 'Ladder', 'Time bombs', 'Plus-minus', 'Finale', 'Division', 'Portals', 'Mirror', 'Trial'];
const _chAboutEn = [
  'Connect neighbouring tiles, diagonals included, so that the digits add up exactly to the target.',
  'Some tiles sit on ice. It cracks when the tile above it leaves in a chain. Thick ice has to be cracked twice.',
  'Stones do not move and stop tiles from falling. A stone cracks when a chain passes next to it (above, below or beside).',
  'A new rule: the digits of the chain are multiplied. For example, 2 × 3 × 4 = 24.',
  'Gems cannot be taken into a chain. Clear the tiles under them: a gem counts when it reaches the very bottom or a stone.',
  'The sum of a chain of three or more tiles must divide by the target. All the mechanics so far are here.',
  'A locked tile cannot be taken into a chain. The lock opens when a chain passes next to it — above, below or beside. Open all the locks.',
  'A new rule: the digits go one step at a time — up (2-3-4-5) or down (9-8-7). The sum no longer matters, the length does.',
  'Some tiles have a ticking counter. It goes down every move. Clear the tile in a chain before it reaches zero — or the bomb explodes and the level is lost.',
  'A new rule: the signs alternate — the first digit is added, the second subtracted, the third added again. For example, 7 − 2 + 4 = 9. At least three tiles.',
  'All the rules and all the mechanics together: sum, product, multiple and ladder, ice, stones, locks, bombs and gems. The hardest levels of the game.',
  'A new rule: the first digit of the chain is divided by the next ones in turn, each time with no remainder. For example, 8 : 2 : 2 = 2. Start from a big digit.',
  'Portals have appeared on the board. Tiles on the two portals of one colour count as neighbours: a chain can jump from one edge of the board to the other.',
  'A new rule: the digits of the chain read the same from both ends, like 3-5-3 or 2-4-4-2, and add up to the target. At least three tiles.',
  'Division, mirror, portals and plus-minus mixed with ice, stones, locks, bombs and gems. The last trial of the game.',
];

const _chKy = [
  ('Сумма', 'Коңшу плиткаларды, анын ичинде кыйгачынан туташтырып, цифралардын суммасы максатка так барабар болсун.'),
  ('Муз', 'Айрым плиткалардын астында муз бар. Анын үстүндөгү плитка чынжырга кеткенде муз жарылат. Калың музду эки жолу талкалоо керек.'),
  ('Таштар', 'Таштар кыймылдабайт жана плиткалардын түшүшүнө тоскоол болот. Чынжыр жанынан (үстүнөн, астынан же капталынан) өткөндө таш жарылат.'),
  ('Көбөйтүндү', 'Жаңы эреже: чынжырдын цифралары көбөйтүлөт. Мисалы, 2 × 3 × 4 = 24.'),
  ('Кристаллдар', 'Кристаллдарды чынжырга алууга болбойт. Алардын астындагы плиткаларды алыңыз: кристалл эң түбүнө же ташка түшкөндө эсептелет.'),
  ('Эселик', 'Үч же андан көп плиткадан турган чынжырдын суммасы максаттагы санга бөлүнүшү керек. Бул жерде бардык механикалар бирге.'),
  ('Кулпулар', 'Кулпудагы плитканы чынжырга алууга болбойт. Чынжыр жанынан — үстүнөн, астынан же капталынан өткөндө кулпу ачылат. Бардык кулпуларды ачыңыз.'),
  ('Тепкич', 'Жаңы эреже: чынжырдын цифралары бирден катары менен жүрөт — өйдө (2-3-4-5) же ылдый (9-8-7). Сумма эми маанилүү эмес, узундук маанилүү.'),
  ('Сааттуу бомбалар', 'Айрым плиткаларда эсептегич чыкылдайт. Ар бир жүрүштө ал азаят. Нөлгө жеткенче плитканы чынжырга алыңыз — болбосо бомба жарылып, деңгээл уттурулат.'),
  ('Плюс-минус', 'Жаңы эреже: чынжырдагы белгилер алмашат — биринчи цифра плюс, экинчиси минус, үчүнчүсү кайра плюс. Мисалы, 7 − 2 + 4 = 9. Жок дегенде үч плитка.'),
  ('Финал', 'Бардык эрежелер жана механикалар бирге: сумма, көбөйтүндү, эселик жана тепкич, муз, таштар, кулпулар, бомбалар жана кристаллдар. Оюндун эң татаал деңгээлдери.'),
  ('Бөлүү', 'Жаңы эреже: чынжырдын биринчи цифрасы кийинкилерине кезек менен, ар дайым калдыксыз бөлүнөт. Мисалы, 8 : 2 : 2 = 2. Чоң цифрадан баштаңыз.'),
  ('Порталдар', 'Талаада порталдар пайда болду. Бир түстөгү эки порталдагы плиткалар коңшу деп эсептелет: чынжыр талаанын бир четинен экинчисине секирип өтө алат.'),
  ('Күзгү', 'Жаңы эреже: чынжырдын цифралары эки жагынан бирдей окулат, мисалы 3-5-3 же 2-4-4-2, ал эми алардын суммасы максатка барабар. Жок дегенде үч плитка.'),
  ('Сынак', 'Бөлүү, күзгү, порталдар жана плюс-минус муз, таштар, кулпулар, бомбалар жана кристаллдар менен аралаш. Оюндун акыркы сынагы.'),
];

String chName(int ci) => isEn ? _chNamesEn[ci] : isKy ? _chKy[ci].$1 : chapters[ci].name;
String chAbout(int ci) => isEn ? _chAboutEn[ci] : isKy ? _chKy[ci].$2 : chapters[ci].about;

String ruleName(Rule r) => isKy
    ? switch (r) { Rule.sum => 'Сумма', Rule.prod => 'Көбөйтүндү', Rule.mult => 'Эселик', Rule.ladder => 'Тепкич', Rule.alt => 'Плюс-минус', Rule.div => 'Бөлүү', Rule.mirror => 'Күзгү' }
    : isEn
    ? switch (r) { Rule.sum => 'Sum', Rule.prod => 'Product', Rule.mult => 'Multiple', Rule.ladder => 'Ladder', Rule.alt => 'Plus-minus', Rule.div => 'Division', Rule.mirror => 'Mirror' }
    : rules[r]!.name;

String ruleText(Rule r, int t) => isKy
    ? switch (r) {
        Rule.sum => 'Чынжырдын суммасы так $t болушу керек',
        Rule.prod => 'Чынжырдын цифралары көбөйтүлөт — так $t чыгышы керек',
        Rule.mult => '3+ плиткадан турган чынжырдын суммасы $t санына бөлүнүшү керек',
        Rule.ladder => 'Цифралар бирден катары менен жүрөт: 3-4-5 же 8-7-6. Жок дегенде $t плитка',
        Rule.alt => 'Белгилер алмашат: биринчи цифра плюс, экинчиси минус, үчүнчүсү плюс… Так $t чыгышы керек',
        Rule.div => 'Биринчи цифра кийинкилерине кезек менен калдыксыз бөлүнөт — так $t чыгышы керек',
        Rule.mirror => 'Цифралар эки жагынан бирдей окулат (3-5-3, 2-4-4-2), ал эми суммасы так $t',
      }
    : isEn
    ? switch (r) {
        Rule.sum => 'The chain must add up to exactly $t',
        Rule.prod => 'The digits of the chain are multiplied — the result must be exactly $t',
        Rule.mult => 'The sum of a chain of 3+ tiles must divide by $t',
        Rule.ladder => 'The digits go one step at a time: 3-4-5 or 8-7-6. At least $t tiles',
        Rule.alt => 'The signs alternate: the first digit plus, the second minus, the third plus… The result must be exactly $t',
        Rule.div => 'The first digit is divided by the next ones in turn, with no remainder — the result must be exactly $t',
        Rule.mirror => 'The digits read the same from both ends (3-5-3, 2-4-4-2), and they add up to exactly $t',
      }
    : rules[r]!.text(t);

String ruleDesc(Rule r, int t) => isKy
    ? switch (r) {
        Rule.sum => 'чынжырдын цифраларын кошуңуз',
        Rule.prod => 'чынжырдын цифраларын көбөйтүңүз',
        Rule.mult => '3+ плитканын суммасы калдыксыз',
        Rule.ladder => 'цифралар катары менен, $t плиткадан',
        Rule.alt => 'плюс, минус, плюс…',
        Rule.div => 'кезек менен калдыксыз бөлүңүз',
        Rule.mirror => 'эки жагынан бирдей',
      }
    : isEn
    ? switch (r) {
        Rule.sum => 'add up the digits',
        Rule.prod => 'multiply the digits',
        Rule.mult => 'sum of 3+ tiles, no remainder',
        Rule.ladder => 'digits in a row, $t+ tiles',
        Rule.alt => 'plus, minus, plus…',
        Rule.div => 'divide in turn, no remainder',
        Rule.mirror => 'the same from both ends',
      }
    : r == Rule.alt
        ? 'плюс, минус, плюс…'
        : rules[r]!.desc(t);

String ruleTitleOf(Level l) => isKy
    ? switch (l.rule) { Rule.mult => '${l.target} эсе', Rule.ladder => '${l.target}+ тепкич', _ => '${ruleName(l.rule)} = ${l.target}' }
    : isEn
    ? switch (l.rule) { Rule.mult => 'Multiple of ${l.target}', Rule.ladder => 'Ladder of ${l.target}+', _ => '${ruleName(l.rule)} = ${l.target}' }
    : ruleTitle(l);

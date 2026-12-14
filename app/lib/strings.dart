// Russian and English texts. Most strings sit next to the code as tr('русский', 'English');
// the logic file keeps its Russian texts, their English versions live here.
import 'dart:ui' show PlatformDispatcher;
import 'logic.dart';
import 'save.dart';

// languages whose speakers usually read Russian better than English
const _ruLike = {'ru', 'ky', 'kk', 'uz', 'be', 'uk', 'tg', 'hy', 'az'};

bool get isEn => (save.lang ?? (_ruLike.contains(PlatformDispatcher.instance.locale.languageCode) ? 'ru' : 'en')) == 'en';

String tr(String ru, String en) => isEn ? en : ru;

// Russian plural: 1 ход, 2 хода, 5 ходов
String ruPlural(int n, String one, String few, String many) {
  final a = n.abs() % 100, b = a % 10;
  if (a >= 11 && a <= 14) return many;
  if (b == 1) return one;
  if (b >= 2 && b <= 4) return few;
  return many;
}

// "5 ходов" / "5 moves"
String count(int n, String one, String few, String many, String enOne, String enMany) => '$n ${isEn ? (n == 1 ? enOne : enMany) : ruPlural(n, one, few, many)}';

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

String chName(int ci) => isEn ? _chNamesEn[ci] : chapters[ci].name;
String chAbout(int ci) => isEn ? _chAboutEn[ci] : chapters[ci].about;

String ruleName(Rule r) => isEn
    ? switch (r) { Rule.sum => 'Sum', Rule.prod => 'Product', Rule.mult => 'Multiple', Rule.ladder => 'Ladder', Rule.alt => 'Plus-minus', Rule.div => 'Division', Rule.mirror => 'Mirror' }
    : rules[r]!.name;

String ruleText(Rule r, int t) => isEn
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

String ruleDesc(Rule r, int t) => isEn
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

String ruleTitleOf(Level l) => isEn
    ? switch (l.rule) { Rule.mult => 'Multiple of ${l.target}', Rule.ladder => 'Ladder of ${l.target}+', _ => '${ruleName(l.rule)} = ${l.target}' }
    : ruleTitle(l);

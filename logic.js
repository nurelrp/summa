// Game rules of Numo, without any drawing: the page (ui.js) and the level-balancing bot (tools/balance.mjs) share it.

export const N = 7;                                   // the board is N×N

// ---------- seeded random numbers, so a level always has the same layout ----------
export function rng(seed) {
  let s = seed >>> 0;
  const next = () => {
    s = (s + 0x6D2B79F5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  next.state = () => s;                               // saved and restored by undo
  next.restore = v => { s = v; };
  return next;
}

// ---------- the rules a chain can follow ----------
export const RULES = {
  sum: { name: 'Сумма', short: t => `= ${t}`, text: t => `Сумма цепочки должна быть ровно ${t}`, min: 2 },
  prod: { name: 'Произведение', short: t => `× = ${t}`, text: t => `Цифры цепочки перемножаются — должно получиться ровно ${t}`, min: 2 },
  mult: { name: 'Кратность', short: t => `÷ ${t}`, text: t => `Сумма цепочки из 3+ плиток должна делиться на ${t}`, min: 3 },
  ladder: { name: 'Лесенка', short: t => `${t}+`, text: t => `Цифры идут подряд по одной: 3-4-5 или 8-7-6. Минимум ${t} плитки`, min: 3 },
  alt: { name: 'Плюс-минус', short: t => `± = ${t}`, text: t => `Знаки чередуются: первая цифра плюс, вторая минус, третья плюс… Должно получиться ровно ${t}`, min: 3 },
  div: { name: 'Деление', short: t => `: = ${t}`, text: t => `Первая цифра делится на следующие по очереди без остатка — должно получиться ровно ${t}`, min: 2 },
  mirror: { name: 'Зеркало', short: t => `⇆ ${t}`, text: t => `Цифры читаются одинаково с обеих сторон (3-5-3, 2-4-4-2), а сумма ровно ${t}`, min: 3 },
};
export const minLen = L => L.rule === 'ladder' ? L.target : RULES[L.rule].min;
// the value of a chain under the alternating rule: 7 − 2 + 4 − 1 …
export const altSum = vals => vals.reduce((a, v, i) => i % 2 ? a - v : a + v, 0);
// the value of a chain under the division rule: 8 : 2 : 2 = 2; NaN once a step leaves a remainder
export const divOf = vals => { let a = vals[0]; for (let i = 1; i < vals.length; i++) { if (a % vals[i]) return NaN; a /= vals[i]; } return a; };
// 3-5-3 and 2-4-4-2 read the same from both ends
export const isMirror = vals => vals.every((v, i) => v === vals[vals.length - 1 - i]);

// ---------- level list: 15 chapters × 10 levels ----------
export const CHAPTERS = [
  { name: 'Сумма', about: 'Соединяйте соседние плитки, в том числе по диагонали, чтобы сумма цифр была ровно равна цели.' },
  { name: 'Лёд', about: 'Под некоторыми плитками лёд. Он трескается, когда плитка над ним уходит в цепочке. Толстый лёд нужно разбить дважды.' },
  { name: 'Камни', about: 'Камни не двигаются и мешают плиткам падать. Камень трескается, когда цепочка проходит рядом с ним (сверху, снизу или сбоку).' },
  { name: 'Произведение', about: 'Новое правило: цифры цепочки перемножаются. Например, 2 × 3 × 4 = 24.' },
  { name: 'Кристаллы', about: 'Кристаллы нельзя брать в цепочку. Убирайте плитки под ними: кристалл засчитывается, когда опустится на самое дно или на камень.' },
  { name: 'Кратность', about: 'Сумма цепочки из трёх и более плиток должна делиться на число цели. Здесь собраны все механики сразу.' },
  { name: 'Замки', about: 'Плитку под замком нельзя брать в цепочку. Замок открывается, когда цепочка проходит рядом с ним — сверху, снизу или сбоку. Откройте все замки.' },
  { name: 'Лесенка', about: 'Новое правило: цифры цепочки идут подряд по одной — вверх (2-3-4-5) или вниз (9-8-7). Сумма больше не важна, важна длина.' },
  { name: 'Часовые бомбы', about: 'На некоторых плитках тикает счётчик. Каждый ход он уменьшается. Уберите плитку в цепочке до нуля — иначе бомба взорвётся и уровень проигран.' },
  { name: 'Плюс-минус', about: 'Новое правило: знаки в цепочке чередуются — первая цифра со знаком плюс, вторая с минусом, третья снова с плюсом. Например, 7 − 2 + 4 = 9. Минимум три плитки.' },
  { name: 'Финал', about: 'Все правила и все механики вместе: сумма, произведение, кратность и лесенка, лёд, камни, замки, бомбы и кристаллы. Самые сложные уровни игры.' },
  { name: 'Деление', about: 'Новое правило: первая цифра цепочки делится на следующие по очереди, и каждый раз без остатка. Например, 8 : 2 : 2 = 2. Начинайте с большой цифры.' },
  { name: 'Порталы', about: 'На поле появились порталы. Плитки на двух порталах одного цвета считаются соседними: цепочка может перепрыгнуть с одного края поля на другой.' },
  { name: 'Зеркало', about: 'Новое правило: цифры цепочки читаются одинаково с обеих сторон, например 3-5-3 или 2-4-4-2, а их сумма равна цели. Минимум три плитки.' },
  { name: 'Испытание', about: 'Деление, зеркало, порталы и плюс-минус вперемешку со льдом, камнями, замками, бомбами и кристаллами. Последнее испытание игры.' },
];
// pairs of portal cells [r1, c1, r2, c2]: the tiles on the two cells of a pair are neighbours
const PORTALS = [
  [[3, 0, 3, 6]],
  [[0, 3, 6, 3]],
  [[0, 0, 6, 6], [0, 6, 6, 0]],
  [[1, 1, 5, 5], [1, 5, 5, 1]],
  [[2, 0, 4, 6], [4, 0, 2, 6]],
  [[3, 0, 3, 6], [0, 3, 6, 3]],
  [[0, 1, 6, 5], [6, 1, 0, 5], [3, 0, 3, 6]],
];

const ICE = [                                         // from easy (middle of the board) to hard (bottom rows, borders)
  (r, c) => r >= 2 && r <= 4 && c >= 2 && c <= 4,
  (r, c) => r === c || r + c === N - 1,
  (r, c) => r >= 1 && r <= 5 && c >= 1 && c <= 5 && (r === 1 || r === 5 || c === 1 || c === 5),
  (r, c) => (r + c) % 2 === 0 && r >= 3,
  (r) => r >= N - 2,
  (r, c) => (r >= 4 && (c <= 1 || c >= 5)) || (r === 6),
  (r) => r >= N - 3,
  (r, c) => r === N - 1 || c === 0 || c === N - 1,
];
const STONES = [
  (r, c) => r === 3 && (c === 1 || c === 5),
  (r, c) => (r === 2 || r === 4) && (c === 2 || c === 4),
  (r, c) => r === 3 && c >= 2 && c <= 4,
  (r, c) => (r === 2 || r === 5) && (c === 1 || c === 5),
  (r, c) => c === 3 && r >= 2 && r <= 4,
  (r, c) => r === 4 && c !== 3,
  (r, c) => (r === 2 && c <= 2) || (r === 4 && c >= 4),
  (r, c) => (r + c === 6 && r >= 2 && r <= 4) || (r === c && r === 3),
];
const LOCKS = [
  (r, c) => r === 3,
  (r, c) => (r === 2 || r === 4) && c % 2 === 1 || r === 6 && c % 3 === 0,
  (r, c) => (c === 3 || r === 3) && !(r === 3 && c === 3),
  (r, c) => r >= 2 && r <= 5 && c >= 1 && c <= 5 && (r + c) % 2 === 0,
  (r, c) => (r + c) % 3 === 0 && r >= 2,
  (r, c) => r >= 5 && c % 2 === 0,
  (r, c) => (r === c || r + c === N - 1) && r !== 3,
];
const PROD_TARGETS = [12, 18, 24, 20, 30, 36, 28, 48, 40, 72];
const MULT_TARGETS = [5, 6, 7, 8, 9, 7, 10, 11, 9, 12];

// moves the bot needs per level, found by tools/balance.mjs (it plays every level many times).
// The bot sees every chain at once, a person does not, so players get a quarter more (see HUMAN).
export const MOVES = [
  5, 16, 6, 7, 10, 19, 7, 11, 18, 8,
  6, 9, 9, 8, 7, 8, 10, 11, 6, 9,
  4, 4, 4, 6, 5, 11, 11, 8, 8, 7,
  6, 8, 8, 5, 8, 8, 9, 5, 6, 6,
  10, 9, 8, 7, 9, 12, 8, 12, 10, 13,
  7, 6, 5, 7, 8, 12, 17, 6, 14, 10,
  6, 7, 10, 11, 6, 13, 8, 10, 8, 8,
  5, 11, 10, 7, 12, 11, 20, 16, 21, 17,
  7, 5, 8, 7, 8, 13, 10, 12, 10, 12,
  5, 6, 8, 6, 4, 9, 8, 6, 12, 9,
  10, 14, 11, 11, 9, 11, 9, 18, 6, 16,
  5, 7, 12, 10, 10, 11, 9, 10, 9, 18,
  9, 7, 8, 11, 12, 12, 16, 16, 12, 9,
  7, 17, 16, 9, 18, 14, 11, 19, 10, 8,
  4, 6, 9, 6, 9, 23, 7, 10, 7, 16,
];

export const HUMAN = m => Math.ceil(m * 1.25) + 1;

export function buildLevels(moves = MOVES) {
  const out = [];
  for (let i = 0; i < moves.length; i++) {
    const ch = Math.floor(i / 10), k = i % 10;
    // the finale used to be levels 91–100: it keeps its seeds, so its boards did not change when chapter 10 was added
    const R = rng(1000 + (ch === 10 ? i - 10 : ch === 9 ? i + 10 : i) * 7919);
    const L = { n: i + 1, chapter: ch, k, rule: 'sum', target: 10, moves: HUMAN(moves[i]), goals: {}, ice: null, stones: null, locks: null, timer: 0, portals: null };
    const grid = f => Array.from({ length: N }, (_, r) => Array.from({ length: N }, (_, c) => f(r, c)));
    const digit = () => 2 + Math.floor(R() * 4);         // 2…5: small digits fit into many chains

    if (ch === 0) {
      L.target = 10 + Math.floor(k / 2);
      if (k % 3 === 0) L.goals.score = 1400 + k * 260;
      else if (k % 3 === 1) L.goals.digit = { v: digit(), count: 10 + k };
      else { L.goals.score = 1000 + k * 180; L.goals.digit = { v: digit(), count: 8 + k }; }
    } else if (ch === 1) {
      L.target = 11 + Math.floor(k * .6);
      const p = ICE[k % ICE.length], thick = k >= 5;   // thick ice never on the edges: chains rarely reach them
      L.ice = grid((r, c) => p(r, c) ? (thick && (r + c) % 3 === 0 && r % 6 && c % 6 ? 2 : 1) : 0);
      L.goals.ice = true;
      if (k >= 7) L.goals.digit = { v: digit(), count: 6 + (k - 7) };
    } else if (ch === 2) {
      L.target = 12 + Math.floor(k * .6);
      const p = STONES[k % STONES.length];
      L.stones = grid((r, c) => p(r, c) ? (k >= 4 && (r + c) % 2 === 0 ? 2 : 1) : 0);   // thick stones from level 25
      L.goals.stones = true;
      L.goals.score = 900 + k * 160;
      if (k >= 5) { L.ice = grid((r, c) => (!p(r, c) && ICE[(k + 3) % ICE.length](r, c)) ? 1 : 0); L.goals.ice = true; }
    } else if (ch === 3) {
      L.rule = 'prod';
      L.target = PROD_TARGETS[k];
      if (k < 3) L.goals.score = 1500 + k * 400;
      else if (k < 6) { L.ice = grid((r, c) => ICE[k - 3](r, c) ? 1 : 0); L.goals.ice = true; }
      else {
        const p = STONES[k % STONES.length];
        L.stones = grid((r, c) => p(r, c) ? 1 : 0); L.goals.stones = true;
        L.goals.score = 1200 + k * 150;
      }
    } else if (ch === 4) {
      L.rule = k % 2 ? 'prod' : 'sum';
      L.target = L.rule === 'sum' ? 12 + Math.floor(k / 2) : [24, 36, 12, 48, 72][k >> 1];
      L.goals.gems = 2 + Math.floor(k / 4);
      if (k >= 4) { const p = STONES[k % STONES.length]; L.stones = grid((r, c) => p(r, c) ? 1 : 0); L.goals.stones = true; }
      if (k >= 7) { L.ice = grid((r, c) => (!L.stones?.[r][c] && ICE[k % ICE.length](r, c)) ? 1 : 0); L.goals.ice = true; }
    } else if (ch === 6) {                            // locks
      L.target = 12 + Math.floor(k / 2);
      const p = LOCKS[k % LOCKS.length];
      L.locks = grid((r, c) => p(r, c) ? 1 : 0);
      L.goals.locks = true;
      if (k < 4) L.goals.digit = { v: 2 + (k % 4), count: 7 + k };
      if (k >= 4 && k < 8) L.goals.score = 1000 + k * 150;
      if (k >= 5) { L.ice = grid((r, c) => ICE[(k + 2) % 4](r, c) ? 1 : 0); L.goals.ice = true; }
      if (k >= 8) { const q = STONES[k % STONES.length]; L.stones = grid((r, c) => q(r, c) ? 1 : 0); L.goals.stones = true; }
    } else if (ch === 7) {                            // ladder
      L.rule = 'ladder';
      L.target = k < 4 ? 3 : 4;
      if (k % 3 === 0) L.goals.score = 700 + k * 110;
      else if (k % 3 === 1) L.goals.digit = { v: 3 + Math.floor(R() * 4), count: 6 + Math.floor(k / 2) };
      else { L.ice = grid((r, c) => ICE[k % 4](r, c) ? 1 : 0); L.goals.ice = true; }
      if (k >= 6) L.goals.gems = 2;
      if (k >= 8) { const q = LOCKS[k % LOCKS.length]; L.locks = grid((r, c) => q(r, c) ? 1 : 0); L.goals.locks = true; }
    } else if (ch === 8) {                            // ticking bombs
      L.rule = k % 2 ? 'prod' : 'sum';
      L.target = L.rule === 'sum' ? 12 + Math.floor(k / 2) : [24, 36, 12, 48, 72][k >> 1];
      L.goals.timers = 3 + Math.floor(k / 2);
      L.timer = 8 - Math.floor(k / 3);
      if (k >= 4) { L.ice = grid((r, c) => ICE[k % 4](r, c) ? 1 : 0); L.goals.ice = true; }
      if (k >= 7) { const q = LOCKS[k % LOCKS.length]; L.locks = grid((r, c) => q(r, c) ? 1 : 0); L.goals.locks = true; }
    } else if (ch === 9) {                            // plus-minus: 7 − 2 + 4 …
      L.rule = 'alt';
      L.target = 4 + Math.floor(k / 2);
      if (k % 3 === 0) L.goals.score = 1500 + k * 220;
      else if (k % 3 === 1) { L.ice = grid((r, c) => ICE[(k + 4) % ICE.length](r, c) ? 1 : 0); L.goals.ice = true; }
      else L.goals.digit = { v: 2 + Math.floor(R() * 5), count: 10 + Math.floor(k / 2) };
      if (k >= 4) { const q = STONES[k % STONES.length]; L.stones = grid((r, c) => q(r, c) ? 1 : 0); L.goals.stones = true; }
      if (k >= 7) { const q = LOCKS[k % LOCKS.length]; L.locks = grid((r, c) => q(r, c) && !L.stones?.[r][c] ? 1 : 0); L.goals.locks = true; }
      if (L.stones && L.ice) L.ice = L.ice.map((row, r) => row.map((x, c) => L.stones[r][c] ? 0 : x));
    } else if (ch === 10) {                           // the finale: everything together
      L.rule = ['sum', 'prod', 'mult', 'ladder'][k % 4];
      L.target = { sum: 14 + Math.floor(k / 3), prod: [24, 36, 48][k % 3], mult: [7, 9, 11][k % 3], ladder: 4 }[L.rule];
      L.ice = grid((r, c) => ICE[k % ICE.length](r, c) ? (r % 6 && c % 6 && (r + c) % 2 === 0 ? 2 : 1) : 0); L.goals.ice = true;
      if (k % 2 === 0) { const q = STONES[k % STONES.length]; L.stones = grid((r, c) => q(r, c) ? 2 : 0); L.goals.stones = true; }
      if (k % 3 === 0) L.goals.score = 1400 + k * 120;
      if (k % 3 === 1) { const q = LOCKS[k % LOCKS.length]; L.locks = grid((r, c) => q(r, c) ? 1 : 0); L.goals.locks = true; }
      if (k % 3 === 2) { L.goals.timers = 3; L.timer = 7; }
      if (k >= 5 && k % 2 === 1) L.goals.gems = 2;
      if (L.stones) {                                 // nothing else sits under a stone
        if (L.ice) L.ice = L.ice.map((row, r) => row.map((x, c) => L.stones[r][c] ? 0 : x));
        if (L.locks) L.locks = L.locks.map((row, r) => row.map((x, c) => L.stones[r][c] ? 0 : x));
      }
    } else if (ch === 11) {                           // division: 8 : 2 : 2 …
      L.rule = 'div';
      L.target = [2, 3, 2, 3, 2, 3, 2, 3, 2, 3][k];
      if (k % 3 === 0) L.goals.score = 500 + k * 60;
      else if (k % 3 === 1) { const vs = { 2: [2, 4, 6], 3: [3, 6, 9], 4: [4, 8] }[L.target]; L.goals.digit = { v: vs[Math.floor(R() * vs.length)], count: 6 + Math.floor(k / 2) }; }
      else { L.ice = grid((r, c) => ICE[k === 2 ? 2 : 0](r, c) ? 1 : 0); L.goals.ice = true; }
      if (k >= 5) { const q = STONES[k % STONES.length]; L.stones = grid((r, c) => q(r, c) ? 1 : 0); L.goals.stones = true; }
      if (k >= 8) { const q = LOCKS[k % LOCKS.length]; L.locks = grid((r, c) => q(r, c) ? 1 : 0); L.goals.locks = true; }
    } else if (ch === 12) {                           // portals
      L.target = 11 + Math.floor(k / 2);
      L.portals = PORTALS[k % PORTALS.length];
      if (k % 2 === 0) { L.ice = grid((r, c) => ICE[(k + 1) % ICE.length](r, c) ? 1 : 0); L.goals.ice = true; }
      else L.goals.digit = { v: digit(), count: 8 + Math.floor(k / 2) };
      if (k >= 3) L.goals.score = 900 + k * 140;
      if (k >= 5) { const q = LOCKS[k % LOCKS.length]; L.locks = grid((r, c) => q(r, c) ? 1 : 0); L.goals.locks = true; }
      if (k >= 7) L.goals.gems = 2;
    } else if (ch === 13) {                           // mirror: 3-5-3
      L.rule = 'mirror';
      L.target = 10 + Math.floor(k / 2);
      if (k % 3 === 0) L.goals.score = 900 + k * 130;
      else if (k % 3 === 1) { L.ice = grid((r, c) => ICE[(k + 2) % ICE.length](r, c) ? 1 : 0); L.goals.ice = true; }
      else L.goals.digit = { v: digit(), count: 7 + Math.floor(k / 2) };
      if (k >= 4) { const q = STONES[k % STONES.length]; L.stones = grid((r, c) => q(r, c) ? 1 : 0); L.goals.stones = true; }
      if (k >= 7) { L.goals.timers = 3; L.timer = 8; }
    } else if (ch === 14) {                           // the trial: the new rules together
      L.rule = ['div', 'mirror', 'sum', 'alt'][k % 4];
      L.target = { div: [2, 3, 2][k % 3], mirror: 10 + k % 3, sum: 13 + Math.floor(k / 3), alt: 5 + k % 3 }[L.rule];
      if (L.rule === 'sum' || k % 2 === 1) L.portals = PORTALS[k % PORTALS.length];
      const ip = L.rule === 'div' || L.rule === 'mirror' ? ICE[0] : ICE[k % ICE.length];   // the new rules are hard enough on their own
      L.ice = grid((r, c) => ip(r, c) ? 1 : 0); L.goals.ice = true;
      if (k % 2 === 0) { const q = STONES[(k + 1) % STONES.length], hp = ip === ICE[0] ? 1 : 2; L.stones = grid((r, c) => q(r, c) ? hp : 0); L.goals.stones = true; }
      if (k % 3 === 1 && L.rule === 'alt') { const q = LOCKS[k % LOCKS.length]; L.locks = grid((r, c) => q(r, c) ? 1 : 0); L.goals.locks = true; }
      if (k % 3 === 2) { L.goals.timers = 3; L.timer = 7; }
      if (k >= 5 && k % 2 === 1) L.goals.gems = 2;
    } else {
      L.rule = 'mult';
      L.target = MULT_TARGETS[k];
      L.ice = grid((r, c) => ICE[(k + 1) % ICE.length](r, c) ? 1 + (k >= 5 && (r * c) % 2 === 0 ? 1 : 0) : 0);
      L.goals.ice = true;
      if (k % 2 === 1 || k >= 6) { const p = STONES[(k + 2) % STONES.length]; L.stones = grid((r, c) => p(r, c) ? (k >= 6 ? 2 : 1) : 0); L.goals.stones = true; if (L.ice) L.ice = L.ice.map((row, r) => row.map((x, c) => L.stones[r][c] ? 0 : x)); }
      if (k >= 3) L.goals.gems = 1 + Math.floor(k / 4);
    }
    if (ch >= 11) {
      if (L.portals && L.stones) for (const [a, b, c, d] of L.portals) { L.stones[a][b] = 0; L.stones[c][d] = 0; }
      if (L.stones) {
        if (L.ice) L.ice = L.ice.map((row, r) => row.map((x, c) => L.stones[r][c] ? 0 : x));
        if (L.locks) L.locks = L.locks.map((row, r) => row.map((x, c) => L.stones[r][c] ? 0 : x));
      }
    }
    out.push(L);
  }
  return out;
}
export const LEVELS = buildLevels();

// ---------- levels made by players: a short code holds the whole level ----------
// Bytes: version, rule, target, moves, score goal ÷ 100, goal digit, its count, gems, ticking bombs, their fuse,
// the number of portals and two cells for each (r·7+c), the 49 cells by fours of bits
// (0–2 ice, +3 a lock, 6–7 a stone with 1–2 hits) and a check byte; then base64url. The app (logic.dart) reads the same codes.
export const RULE_KEYS = ['sum', 'prod', 'mult', 'ladder', 'alt', 'div', 'mirror'];
export const CUSTOM_LIMITS = {                        // the targets the constructor offers for each rule
  sum: [6, 30], prod: [4, 72], mult: [3, 12], ladder: [3, 5], alt: [1, 9], div: [1, 4], mirror: [6, 20],
};
export const ruleChapter = rule => LEVELS.find(l => l.rule === rule).chapter;   // colours and the rules card
const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
const checkByte = bytes => (bytes.reduce((a, b) => a + b, 0) & 255) ^ 0x5A;

export function encodeLevel(L) {
  const g = L.goals, p = L.portals || [];
  const bytes = [1, RULE_KEYS.indexOf(L.rule), L.target, L.moves, Math.round((g.score || 0) / 100), g.digit?.v || 0, g.digit?.count || 0,
    g.gems || 0, g.timers || 0, g.timers ? L.timer : 0, p.length];
  for (const [a, b, c, d] of p) bytes.push(a * N + b, c * N + d);
  const cell = i => {
    const r = Math.floor(i / N), c = i % N, st = L.stones?.[r][c] || 0;
    return st ? 5 + Math.min(st, 2) : Math.min(L.ice?.[r][c] || 0, 2) + (L.locks?.[r][c] ? 3 : 0);
  };
  for (let i = 0; i < N * N; i += 2) bytes.push(cell(i) << 4 | (i + 1 < N * N ? cell(i + 1) : 0));
  bytes.push(checkByte(bytes));
  let bits = 0, acc = 0, out = '';
  for (const b of bytes) { acc = acc << 8 | b; bits += 8; while (bits >= 6) { bits -= 6; out += B64[(acc >> bits) & 63]; } acc &= (1 << bits) - 1; }
  if (bits) out += B64[(acc << (6 - bits)) & 63];
  return out;
}

// the level from a code, or null when the code is broken or asks for something the game cannot play
export function decodeLevel(code) {
  const s = String(code || '').trim().replace(/^.*[#=]/, '');
  const bytes = [];
  let bits = 0, acc = 0;
  for (const ch of s) {
    const v = B64.indexOf(ch);
    if (v < 0) return null;
    acc = acc << 6 | v; bits += 6;
    if (bits >= 8) { bits -= 8; bytes.push((acc >> bits) & 255); acc &= (1 << bits) - 1; }
  }
  if (bytes.length < 12 || bytes[0] !== 1) return null;
  const np = bytes[10], need = 11 + np * 2 + 25 + 1;
  if (np > 3 || bytes.length !== need || checkByte(bytes.slice(0, -1)) !== bytes[need - 1]) return null;
  const rule = RULE_KEYS[bytes[1]];
  if (!rule) return null;
  const [lo, hi] = CUSTOM_LIMITS[rule], target = bytes[2], moves = bytes[3];
  if (target < lo || target > hi || moves < 5 || moves > 60) return null;
  const grid = () => Array.from({ length: N }, () => Array(N).fill(0));
  const ice = grid(), stones = grid(), locks = grid();
  let anyIce = false, anyStone = false, anyLock = false;
  for (let i = 0; i < N * N; i++) {
    const v = (bytes[11 + np * 2 + (i >> 1)] >> (i % 2 ? 0 : 4)) & 15, r = Math.floor(i / N), c = i % N;
    if (v > 7) return null;
    if (v >= 6) { stones[r][c] = v - 5; anyStone = true; } else { ice[r][c] = v % 3; locks[r][c] = v >= 3 ? 1 : 0; anyIce ||= v % 3 > 0; anyLock ||= v >= 3; }
  }
  const portals = [];
  for (let k = 0; k < np; k++) {
    const a = bytes[11 + k * 2], b = bytes[12 + k * 2];
    if (a >= N * N || b >= N * N || a === b) return null;
    portals.push([Math.floor(a / N), a % N, Math.floor(b / N), b % N]);
  }
  const goals = {};
  if (bytes[4]) goals.score = bytes[4] * 100;
  if (bytes[5]) { if (bytes[5] > 9 || !bytes[6]) return null; goals.digit = { v: bytes[5], count: bytes[6] }; }
  if (anyIce) goals.ice = true;
  if (anyStone) goals.stones = true;
  if (anyLock) goals.locks = true;
  if (bytes[7]) goals.gems = Math.min(bytes[7], 9);
  if (bytes[8]) { if (bytes[9] < 3 || bytes[9] > 20) return null; goals.timers = Math.min(bytes[8], 9); }
  if (!Object.keys(goals).length) return null;
  return { n: 0, chapter: ruleChapter(rule), k: 0, rule, target, moves, goals, custom: true, timer: goals.timers ? bytes[9] : 0,
    ice: anyIce ? ice : null, stones: anyStone ? stones : null, locks: anyLock ? locks : null, portals: np ? portals : null };
}

// everyone who opens a code gets the same first board
export function codeSeed(code) {
  let h = 2166136261;
  for (const ch of code) { h ^= ch.charCodeAt(0); h = Math.imul(h, 16777619) >>> 0; }
  return h & 0x3fffffff;
}

// ---------- one game of one level ----------
const WEIGHTS = {
  sum: [0, 14, 14, 13, 12, 11, 10, 9, 9, 8],
  prod: [0, 8, 15, 15, 13, 9, 12, 6, 9, 8],
  mult: [0, 12, 12, 12, 12, 11, 11, 10, 10, 10],
  ladder: [0, 10, 11, 12, 12, 12, 12, 12, 11, 10],
  alt: [0, 12, 12, 12, 11, 11, 11, 11, 10, 9],
  div: [0, 3, 14, 12, 12, 5, 12, 3, 12, 10],
  mirror: [0, 14, 14, 13, 12, 11, 10, 9, 9, 8],
};
// can this digit be part of a division chain that gives t? (as the first digit, or dividing one)
const divUseful = (v, t) => v % t === 0 || [1, 2, 3, 4, 5, 6, 7, 8, 9].some(f => f % t === 0 && (f / t) % v === 0);
const free = t => t?.t === 'num' && !t.lock;          // a tile that can go into a chain
const key = (r, c) => r * N + c;
const near8 = (a, b) => Math.abs(a.r - b.r) <= 1 && Math.abs(a.c - b.c) <= 1 && (a.r !== b.r || a.c !== b.c);

export class Game {
  constructor(level, seed = (Math.random() * 1e9) | 0) {
    this.L = level;
    this.rand = rng(seed);
    this.link = new Map();                            // portal cell → its pair
    for (const [a, b, c, d] of level.portals || []) { this.link.set(key(a, b), { r: c, c: d }); this.link.set(key(c, d), { r: a, c: b }); }
    this.nextId = 1;
    this.moves = level.moves;
    this.score = 0;
    this.digits = 0;                                  // cleared tiles with the goal digit
    this.gems = 0;                                    // gems that reached the bottom
    this.defused = 0;                                 // ticking bombs cleared in time
    this.boom = false;                                // a ticking bomb reached zero
    this.ice = Array.from({ length: N }, (_, r) => Array.from({ length: N }, (_, c) => level.ice?.[r][c] || 0));
    this.board = Array.from({ length: N }, (_, r) => Array.from({ length: N }, (_, c) => {
      const hp = level.stones?.[r][c];
      if (hp) return this.make({ t: 'stone', hp });
      const t = this.num();
      if (level.locks?.[r][c]) t.lock = true;
      return t;
    }));
    if (level.goals.timers) {                         // one ticking bomb from the start
      const r = 1 + Math.floor(this.rand() * 3), c = 1 + Math.floor(this.rand() * 5), t = this.board[r][c];
      if (free(t)) { t.timer = level.timer; t.x2 = false; }
    }
    if (level.goals.gems) {                           // a couple of gems in the top rows to start with
      for (let i = 0; i < Math.min(2, level.goals.gems); i++) {
        for (let tries = 0; tries < 20; tries++) {
          const r = Math.floor(this.rand() * 2), c = Math.floor(this.rand() * N);
          if (this.board[r][c].t === 'num') { this.board[r][c] = this.make({ t: 'gem' }); break; }
        }
      }
    }
    this.ensureMove();
  }

  make(tile) { tile.id = this.nextId++; return tile; }
  num() {
    let w = WEIGHTS[this.L.rule];
    if (this.L.rule === 'prod') w = w.map((x, v) => this.L.target % v ? x * .15 : x);   // digits that can never fit are rare
    if (this.L.rule === 'div') w = w.map((x, v) => v && divUseful(v, this.L.target) ? x : x * .15);
    if (this.board) {                                 // digits the board already has too many of come less often
      const have = Array(10).fill(0); let all = 0;
      for (const row of this.board) for (const t of row) if (t?.t === 'num') { have[t.v]++; all++; }
      const base = w.reduce((a, b) => a + b, 0);
      w = w.map((x, v) => x ? x / (0.5 + have[v] / Math.max(1, all * x / base)) : 0);
    }
    const total = w.reduce((a, b) => a + b, 0);
    let x = this.rand() * total, v = 1;
    for (; v <= 9; v++) { x -= w[v]; if (x < 0) break; }
    return this.make({ t: 'num', v: Math.min(v, 9), x2: this.rand() < .035 });
  }
  spawn() {                                           // a new tile falling in from above
    const tm = this.L.goals.timers;
    if (tm) {
      const onBoard = this.board.flat().filter(t => t?.timer).length;
      if (onBoard < 2 && onBoard + this.defused < tm && this.rand() < .13) { const t = this.num(); t.timer = this.L.timer; t.x2 = false; return t; }
    }
    const g = this.L.goals.gems;
    if (g) {
      const onBoard = this.board.flat().filter(t => t?.t === 'gem').length;
      if (onBoard < 2 && onBoard + this.gems < g && this.rand() < .18) return this.make({ t: 'gem' });
    }
    return this.num();
  }

  // ---------- goals ----------
  iceLeft() { return this.ice.flat().filter(x => x > 0).length; }
  stonesLeft() { return this.board.flat().filter(t => t?.t === 'stone').length; }
  locksLeft() { return this.board.flat().filter(t => t?.lock).length; }
  goals() {
    const g = this.L.goals, list = [];
    if (g.score) list.push({ kind: 'score', have: this.score, need: g.score });
    if (g.digit) list.push({ kind: 'digit', v: g.digit.v, have: this.digits, need: g.digit.count });
    if (g.ice) list.push({ kind: 'ice', left: this.iceLeft() });
    if (g.stones) list.push({ kind: 'stones', left: this.stonesLeft() });
    if (g.gems) list.push({ kind: 'gems', have: this.gems, need: g.gems });
    if (g.locks) list.push({ kind: 'locks', left: this.locksLeft() });
    if (g.timers) list.push({ kind: 'timers', have: this.defused, need: g.timers });
    return list.map(x => ({ ...x, done: x.left !== undefined ? x.left === 0 : x.have >= x.need }));
  }
  won() { return !this.L.marathon && this.goals().every(g => g.done); }   // marathon and endless have no goals
  lost() { return !this.won() && (this.moves <= 0 || this.boom); }
  stars() {
    const part = this.moves / this.L.moves;
    return part >= .3 ? 3 : part >= .12 ? 2 : 1;
  }

  // ---------- checking a chain ----------
  ruleOk(vals) {
    const t = this.L.target, rule = this.L.rule;
    if (vals.length < minLen(this.L)) return false;
    if (rule === 'ladder') { const d = vals[1] - vals[0]; return Math.abs(d) === 1 && vals.every((v, i) => !i || v - vals[i - 1] === d); }
    if (rule === 'sum') return vals.reduce((a, b) => a + b, 0) === t;
    if (rule === 'prod') return vals.reduce((a, b) => a * b, 1) === t;
    if (rule === 'alt') return altSum(vals) === t;
    if (rule === 'div') return divOf(vals) === t;
    if (rule === 'mirror') return isMirror(vals) && vals.reduce((a, b) => a + b, 0) === t;
    return vals.reduce((a, b) => a + b, 0) % t === 0;
  }
  // two cells a chain can step between: next to each other, or the two cells of a portal
  linked(a, b) { return near8(a, b) || (this.link.get(key(a.r, a.c))?.r === b.r && this.link.get(key(a.r, a.c))?.c === b.c); }
  valid(path) {
    const seen = new Set();
    for (let i = 0; i < path.length; i++) {
      const p = path[i], tile = this.board[p.r]?.[p.c];
      if (!free(tile) || seen.has(key(p.r, p.c))) return false;
      if (i && !this.linked(path[i - 1], p)) return false;
      seen.add(key(p.r, p.c));
    }
    return this.ruleOk(path.map(p => this.board[p.r][p.c].v));
  }
  // value shown while the player draws: running sum or product (the length for a ladder)
  running(path) {
    const vals = path.map(p => this.board[p.r][p.c].v);
    if (this.L.rule === 'ladder') return vals.length;
    if (this.L.rule === 'alt') return altSum(vals);
    if (this.L.rule === 'div') return divOf(vals);
    return this.L.rule === 'prod' ? vals.reduce((a, b) => a * b, 1) : vals.reduce((a, b) => a + b, 0);
  }

  // all (or up to `limit`) valid chains of up to maxLen tiles; `from` keeps only chains that start in that cell
  paths(limit = 1, maxLen = 7, perStart = Infinity, from = null) {
    const out = [], seen = new Set(), t = this.L.target, rule = this.L.rule, min = minLen(this.L);
    if (rule === 'mult' || rule === 'alt') maxLen = Math.min(maxLen, 5);
    let mine = 0;
    const full = () => out.length >= limit || mine >= perStart;
    const dfs = (r, c, acc, agg) => {
      if (full()) return;
      if (acc.length >= min) {
        const ok = rule === 'ladder' ? true : rule === 'mirror' ? agg === t && isMirror(acc.map(p => this.board[p.r][p.c].v)) : rule === 'mult' ? agg % t === 0 : agg === t;
        if (ok) { out.push(acc.slice()); mine++; }
      }
      if (acc.length >= maxLen) return;
      if ((rule === 'sum' || rule === 'mirror') && agg >= t) return;   // numbers are positive, the sum only grows
      if (rule === 'prod' && (agg > t || t % agg)) return;
      if (rule === 'div' && agg < t) return;           // dividing never makes the number bigger
      const step = (nr, nc) => {
        const tile = this.board[nr][nc], k = key(nr, nc);
        if (!free(tile) || seen.has(k)) return;
        if (rule === 'div' && agg % tile.v) return;
        if (rule === 'ladder') {                       // agg is the last digit; the step must keep the direction
          const d = tile.v - agg;
          if (Math.abs(d) !== 1) return;
          if (acc.length >= 2) { const a = this.board[acc[0].r][acc[0].c].v, b = this.board[acc[1].r][acc[1].c].v; if (d !== b - a) return; }
        }
        seen.add(k); acc.push({ r: nr, c: nc });
        dfs(nr, nc, acc, rule === 'prod' ? agg * tile.v : rule === 'div' ? agg / tile.v : rule === 'ladder' ? tile.v : rule === 'alt' && acc.length % 2 === 0 ? agg - tile.v : agg + tile.v);
        acc.pop(); seen.delete(k);
      };
      for (let dr = -1; dr <= 1; dr++) for (let dc = -1; dc <= 1; dc++) {
        const nr = r + dr, nc = c + dc;
        if (!(dr || dc) || nr < 0 || nc < 0 || nr >= N || nc >= N) continue;
        step(nr, nc);
        if (full()) return;
      }
      const far = this.link.get(key(r, c));
      if (far) step(far.r, far.c);
    };
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
      const tile = this.board[r][c];
      if (!free(tile) || (from && (from.r !== r || from.c !== c))) continue;
      seen.add(key(r, c)); mine = 0;
      dfs(r, c, [{ r, c }], tile.v);
      seen.delete(key(r, c));
      if (out.length >= limit) return out;
    }
    return out;
  }
  ensureMove() {
    let n = 0;
    while (!this.paths(1).length && n++ < 200) {
      for (const row of this.board) for (const t of row) if (t?.t === 'num') { t.v = this.num().v; this.nextId--; }
    }
    return n > 0;                                     // true if the board had to be reshuffled
  }

  // cells the goals need cleared: ice, and the cell right under each gem
  goalCells() {
    const out = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
      if (!free(this.board[r][c])) continue;
      if (this.ice[r][c] > 0 || this.board[r - 1]?.[c]?.t === 'gem' || this.board[r][c].timer) out.push({ r, c });
    }
    return out;
  }
  // a goal cell that has been stuck (no chain can start in it) for two moves in a row gets a digit that fits
  rescue() {
    const fixed = [], stuck = this.stuck || (this.stuck = new Map());
    const cells = this.goalCells(), now = new Set(cells.map(p => key(p.r, p.c)));
    for (const k of [...stuck.keys()]) if (!now.has(k)) stuck.delete(k);
    for (const p of cells) {
      const k = key(p.r, p.c), tile = this.board[p.r][p.c];
      if (this.paths(1, 7, Infinity, p).length) { stuck.delete(k); continue; }
      const n = (stuck.get(k) || 0) + 1;
      stuck.set(k, n);
      if (n < 2) continue;
      const old = tile.v, order = [1, 2, 3, 4, 5, 6, 7, 8, 9].sort(() => this.rand() - .5);
      for (const v of order) {
        tile.v = v;
        if (this.paths(1, 7, Infinity, p).length) break;
      }
      if (!this.paths(1, 7, Infinity, p).length) tile.v = old;
      else { stuck.delete(k); if (tile.v !== old) fixed.push({ ...p }); }
    }
    return fixed;
  }

  // ---------- playing a chain ----------
  play(path) {
    if (!this.valid(path) || this.moves <= 0 || this.won()) return null;
    const ev = { n: path.length, blasts: [], bomb: null, shuffled: false, unlocked: [], defused: 0 };
    const kill = new Map();                           // key → cell
    path.forEach(p => kill.set(key(p.r, p.c), p));
    // bombs in the chain blow up the 3×3 around them (and set off other bombs)
    const queue = path.filter(p => this.board[p.r][p.c].bomb);
    const blasted = new Set();
    while (queue.length) {
      const b = queue.shift();
      if (blasted.has(key(b.r, b.c))) continue;
      blasted.add(key(b.r, b.c)); ev.blasts.push(b);
      for (let dr = -1; dr <= 1; dr++) for (let dc = -1; dc <= 1; dc++) {
        const r = b.r + dr, c = b.c + dc, tile = this.board[r]?.[c];
        if (!tile) continue;
        if (tile.t === 'num') { kill.set(key(r, c), { r, c }); if (tile.bomb) queue.push({ r, c }); }
        if (tile.t === 'stone') tile.hp = 0;           // a blast breaks a stone at once
      }
    }
    // stones next to the chain (up, down, left, right) crack, locks next to it open
    const hit = new Set();
    for (const p of kill.values()) {
      for (const [dr, dc] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const r = p.r + dr, c = p.c + dc, tile = this.board[r]?.[c];
        if (tile?.t === 'stone' && !hit.has(tile.id)) { hit.add(tile.id); tile.hp -= 1; }
        if (tile?.lock && !kill.has(key(r, c))) { tile.lock = false; ev.unlocked.push({ r, c }); }
      }
    }
    // score
    const x2 = path.some(p => this.board[p.r][p.c].x2);
    let gained = path.length * path.length * 10 + (kill.size - path.length) * 15;
    if (x2) gained *= 2;
    this.score += gained;
    ev.gained = gained; ev.x2 = x2;
    // clear tiles, crack ice, defuse ticking bombs
    for (const p of kill.values()) {
      const tile = this.board[p.r][p.c];
      if (tile.timer) { this.defused += 1; ev.defused += 1; }
      if (this.L.goals.digit && tile.v === this.L.goals.digit.v) this.digits += 1;
      if (this.ice[p.r][p.c] > 0) this.ice[p.r][p.c] -= 1;
      this.board[p.r][p.c] = null;
    }
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
      const t = this.board[r][c];
      if (t?.t === 'stone' && t.hp <= 0) this.board[r][c] = null;
    }
    // a long chain leaves a bomb where it ended
    const bombLen = this.L.rule === 'prod' || this.L.rule === 'div' ? 4 : 5;   // a ladder of 5 is 1-2-3-4-5 and the like
    if (path.length >= bombLen) {
      const last = path[path.length - 1], b = this.num();
      b.bomb = true; b.x2 = false;
      this.board[last.r][last.c] = b;
      ev.bomb = last;
    }
    this.tick(ev);
    this.fall();
    if (!this.L.endless) this.moves -= 1;
    this.chains = (this.chains || 0) + 1;
    if (this.L.marathon) {                            // a new target after every chain; in endless mode it grows every 10 chains
      this.L.target = 10 + Math.floor(this.rand() * 7) + (this.L.endless ? this.stage() - 1 : 0);
      ev.target = this.L.target;
    }
    if (!this.won() && this.boom) ev.boom = true;
    if (!this.won() && !this.boom && this.moves > 0) { ev.rescued = this.rescue(); ev.shuffled = this.ensureMove(); }
    return ev;
  }
  stage() { return 1 + Math.min(12, Math.floor((this.chains || 0) / 10)); }   // endless mode: 1, 2, 3 …

  // ---------- undo: everything a move can change, including the random numbers ----------
  snapshot() {
    return JSON.stringify({
      rand: this.rand.state(), nextId: this.nextId, moves: this.moves, score: this.score, digits: this.digits, gems: this.gems,
      defused: this.defused, boom: this.boom, chains: this.chains || 0, target: this.L.target, ice: this.ice, board: this.board,
      stuck: [...(this.stuck || new Map())],
    });
  }
  restore(snap) {
    const x = JSON.parse(snap);
    this.rand.restore(x.rand);
    Object.assign(this, { nextId: x.nextId, moves: x.moves, score: x.score, digits: x.digits, gems: x.gems, defused: x.defused, boom: x.boom, chains: x.chains, ice: x.ice, board: x.board });
    this.L.target = x.target;
    this.stuck = new Map(x.stuck);
  }

  // every ticking bomb still on the board counts down; one at zero ends the level
  tick(ev) {
    for (const row of this.board) for (const t of row) {
      if (!t?.timer) continue;
      t.timer -= 1;
      if (t.timer <= 0 && !this.won()) { this.boom = true; ev.boomAt = t.id; }
    }
  }

  // ---------- boosters: they do not cost a move ----------
  hammer(r, c) {                                      // breaks one tile or stone
    const tile = this.board[r]?.[c];
    if (!tile || tile.t === 'gem' || this.won() || this.lost()) return null;
    if (tile.t === 'num') {
      if (this.L.goals.digit && tile.v === this.L.goals.digit.v) this.digits += 1;
      if (tile.timer) this.defused += 1;
      if (this.ice[r][c] > 0) this.ice[r][c] -= 1;
    }
    this.board[r][c] = null;
    this.fall();
    const ev = { shuffled: false };
    if (!this.won()) ev.shuffled = this.ensureMove();
    return ev;
  }
  shuffle() {                                         // new digits everywhere; locks, bombs and timers stay
    if (this.won() || this.lost()) return false;
    for (const row of this.board) for (const t of row) if (t?.t === 'num') { t.v = this.num().v; this.nextId--; }
    this.ensureMove();
    return true;
  }

  // tiles fall inside each stretch of a column between stones; new tiles fill the gaps from above
  fall() {
    for (;;) {
      for (let c = 0; c < N; c++) {
        let bottom = N - 1;
        while (bottom >= 0) {
          let top = bottom;
          while (top >= 0 && this.board[top][c]?.t !== 'stone') top--;
          // the stretch is rows top+1 … bottom
          const movable = [];
          for (let r = bottom; r > top; r--) if (this.board[r][c]) movable.push(this.board[r][c]);
          let r = bottom;
          for (const t of movable) this.board[r--][c] = t;
          let born = 0;
          for (; r > top; r--) { const t = this.spawn(); t.from = ++born; this.board[r][c] = t; }
          bottom = top - 1;
        }
      }
      // gems on the bottom row, or resting on a stone, are collected
      let got = 0;
      for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
        if (this.board[r][c]?.t === 'gem' && (r === N - 1 || this.board[r + 1][c]?.t === 'stone')) { this.board[r][c] = null; this.gems += 1; got++; }
      }
      if (!got) break;
    }
  }
}

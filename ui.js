// «Сумма»: screens, board drawing, input, sound and saved progress. The rules live in logic.js.
import { LEVELS, CHAPTERS, RULES, Game, N } from './logic.js';
import { best } from './tools/bot.mjs';

const $ = s => document.querySelector(s);
const CH_COLORS = ['#ff5a3c', '#5ec8f8', '#9aa3b0', '#ffc21a', '#a560e8', '#2fbf71', '#5b6478', '#14b8a6', '#ff8a1f', '#2d5bd8'];
const HINTS = 3, HAMMERS = 1, SHUFFLES = 1;
const CH_ICON = ['Σ', '', '', '×', '', '÷', '', '123', '', '★'];
const chi = (ci, extra = '') => `<span class="chi c${ci} ${extra}">${CH_ICON[ci]}</span>`;
const OP = { sum: 'Σ', prod: '×', mult: '÷', ladder: '↗' };
const DESC = {
  sum: () => 'сложите цифры цепочки',
  prod: () => 'перемножьте цифры цепочки',
  mult: () => 'сумма 3+ плиток без остатка',
  ladder: t => `цифры подряд, от ${t} плиток`,
};
const NAME = { sum: 'Сумма', prod: 'Произведение', mult: 'Кратность', ladder: 'Лесенка' };
const ruleTitle = L => L.rule === 'mult' ? `Кратно ${L.target}` : L.rule === 'ladder' ? `Лесенка из ${L.target}+` : `${NAME[L.rule]} = ${L.target}`;
const minOf = L => L.rule === 'ladder' ? L.target : RULES[L.rule].min;
const MAX_STARS = LEVELS.length * 3;

// little pictures of each chapter's idea for the rules cards
const mt = (v, extra = '') => `<span class="mt${extra}" data-v="${v}">${v}${extra.includes('lock') ? '<i></i>' : ''}</span>`;
const BR = '<i class="br"></i>', NO = '<b class="no">✗</b>';
const DEMOS = [
  { row: [mt(4, ' on'), '+', mt(5, ' on'), '+', mt(3, ' on'), '=', '<b class="ok">12 ✓</b>'], text: 'Соединяйте соседние плитки — сумма цепочки должна совпасть с целью.' },
  { row: [mt(5, ' ice on'), mt(7, ' on'), '→', '<span class="mt empty"></span>'], text: 'Плитка во льду участвует в цепочке как обычная — и лёд под ней трескается. Толстый лёд надо разбить дважды.' },
  { row: [mt(6, ' on'), mt(6, ' on'), '<span class="mt stone"></span>', '→', '<span class="mt stone cracked"></span>'], text: 'Камень нельзя взять в цепочку, но он трескается, когда цепочка проходит рядом. Бомба разбивает камень сразу.' },
  { row: [mt(2, ' on'), '×', mt(3, ' on'), '×', mt(4, ' on'), '=', '<b class="ok">24 ✓</b>'], text: 'Цифры цепочки перемножаются. Единицы ничего не меняют, а лишняя цифра сразу «перелетает» цель.' },
  { row: ['<span class="mt gem"></span>', '<span class="down">↓</span>', mt(5, ' on'), mt(7, ' on')], text: 'Убирайте плитки под кристаллом — он падает вниз. Кристалл засчитан, когда коснётся дна или камня.' },
  { row: [mt(4, ' on'), '+', mt(5, ' on'), '+', mt(6, ' on'), '=', '<b class="ok">15 ÷ 5 ✓</b>'], text: 'Сумма может быть любой — главное, чтобы она делилась на цель без остатка. Минимум 3 плитки.' },
  { row: [mt(3, ' lock'), mt(4, ' on'), mt(8, ' on'), '→', mt(3)], text: 'Плитку под замком брать нельзя. Проведите цепочку рядом — сверху, снизу или сбоку — и замок откроется.' },
  { row: [mt(3, ' on'), mt(4, ' on'), mt(5, ' on'), mt(6, ' on'), '<b class="ok">✓</b>', BR, mt(8, ' on'), mt(7, ' on'), mt(6, ' on'), '<b class="ok">✓</b>', BR, mt(3), mt(5), mt(6), NO, mt(4), mt(5), mt(4), NO], text: 'Цифры идут подряд по одной — вверх или вниз, не меняя направления. Сумма не важна, важна длина цепочки.' },
  { row: [mt(5, ' timer'), '<span class="down">→</span>', mt(5, ' timer t1')], text: 'Счётчик на плитке уменьшается каждый ход. Возьмите её в цепочку до нуля — иначе взрыв и поражение.' },
  { row: ['<span class="mt ice">2</span>', '<span class="mt stone"></span>', mt(3, ' lock'), mt(5, ' timer'), '<span class="mt gem"></span>'], text: 'Всё сразу: правило меняется от уровня к уровню, на поле лёд, камни, замки, бомбы и кристаллы.' },
];
const demoHtml = ci => `<div class="demo"><div class="demo-row">${DEMOS[ci].row.join('')}</div><p>${DEMOS[ci].text}</p></div>`;
const vibrate = ms => { try { if (navigator.userActivation?.hasBeenActive) navigator.vibrate?.(ms); } catch { /* not supported */ } };
const setTheme = ci => {                               // each chapter has its own look on the game screen
  const h = document.documentElement;
  if (ci === null) delete h.dataset.theme; else h.dataset.theme = ci;
  document.querySelector('meta[name=theme-color]')?.setAttribute('content', getComputedStyle(h).getPropertyValue('--bg').trim());
};
const setChapterColor = ci => { document.documentElement.style.setProperty('--chc', CH_COLORS[ci]); document.documentElement.dataset.ch = ci; };

// slowly rising digits behind everything
(() => {
  const box = document.getElementById('bg-digits');
  for (let i = 0; i < 16; i++) {
    const d = document.createElement('span');
    d.textContent = 1 + Math.floor(Math.random() * 9);
    d.style.left = Math.random() * 100 + '%';
    d.style.fontSize = 28 + Math.random() * 60 + 'px';
    d.style.animationDuration = 18 + Math.random() * 22 + 's';
    d.style.animationDelay = -Math.random() * 40 + 's';
    box.append(d);
  }
})();

// ---------- saved progress ----------
const SAVE_KEY = 'summa.v1';
const save = (() => {
  const base = { stars: {}, best: {}, seen: {}, sound: true, marathon: 0, daily: {} };
  try { return { ...base, ...JSON.parse(localStorage.getItem(SAVE_KEY) || '{}') }; }
  catch { return base; }
})();
const store = () => { try { localStorage.setItem(SAVE_KEY, JSON.stringify(save)); } catch { /* private mode */ } };
const starsOf = n => save.stars[n] || 0;
const unlocked = () => true;                           // every level is open from the start
const totalStars = () => Object.values(save.stars).reduce((a, b) => a + b, 0);
const nextLevel = () => { for (const L of LEVELS) if (!starsOf(L.n)) return L.n; return LEVELS.length; };

// the puzzle of the day: the same hard level and the same board for everyone on that date
const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const dayNum = () => { const [y, m, d] = today().split('-').map(Number); return Math.round(Date.UTC(y, m - 1, d) / 864e5); };
const dailyLevel = () => LEVELS[40 + (dayNum() * 37) % 60];

// ---------- sound (synthesised, no files) ----------
let ac = null;
function tone(freq, dur = .09, type = 'triangle', vol = .14, when = 0) {
  if (!save.sound) return;
  try {
    ac ||= new (window.AudioContext || window.webkitAudioContext)();
    const t = ac.currentTime + when, o = ac.createOscillator(), g = ac.createGain();
    o.type = type; o.frequency.value = freq;
    g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.001, t + dur);
    o.connect(g).connect(ac.destination); o.start(t); o.stop(t + dur + .02);
  } catch { /* no audio */ }
}
const sfx = {
  pick: i => tone(330 * Math.pow(2, Math.min(i, 12) / 12 * 1.5), .08),
  ok: n => [0, 4, 7, 12].slice(0, Math.min(4, 1 + Math.floor(n / 2))).forEach((s, i) => tone(523 * Math.pow(2, s / 12), .16, 'triangle', .14, i * .06)),
  bad: () => { tone(160, .18, 'square', .07); tone(120, .22, 'square', .06, .08); },
  boom: () => { tone(90, .35, 'sawtooth', .12); tone(60, .4, 'sine', .2, .02); },
  gem: () => [0, 7, 12, 19].forEach((s, i) => tone(784 * Math.pow(2, s / 12), .12, 'sine', .1, i * .05)),
  win: () => [0, 4, 7, 12, 16].forEach((s, i) => tone(523 * Math.pow(2, s / 12), .25, 'triangle', .15, i * .1)),
  lose: () => [7, 4, 0, -5].forEach((s, i) => tone(330 * Math.pow(2, s / 12), .25, 'sine', .12, i * .14)),
  tick: () => tone(1250, .05, 'square', .05),
  unlock: () => { tone(880, .07, 'square', .06); tone(1320, .1, 'triangle', .1, .06); },
  hammer: () => { tone(140, .12, 'square', .12); tone(90, .2, 'sine', .18, .03); },
};

// ---------- screens ----------
function show(id) {
  for (const s of document.querySelectorAll('.screen')) s.hidden = s.id !== id;
  window.scrollTo(0, 0);
}
function openCard(html, onReady) {
  $('#card').innerHTML = html;
  $('#overlay').hidden = false;
  onReady?.($('#card'));
  $('#card').querySelector('button')?.focus();
}
const closeCard = () => { $('#overlay').hidden = true; };

function menu() {
  $('#menu-stars').textContent = totalStars() ? `★ ${totalStars()} из ${MAX_STARS}` : '';
  $('#marathon-rec').textContent = save.marathon ? `рекорд ${save.marathon}` : '30 ходов';
  const d = save.daily[today()];
  $('#daily-st').textContent = d ? '★'.repeat(d) + ' решена' : `уровень ${dailyLevel().n}`;
  $('#daily').classList.toggle('done', !!d);
  $('#ch-row').innerHTML = CHAPTERS.map((_, i) => chi(i)).join('');
  setChapterColor(0); setTheme(null);
  $('#play').textContent = totalStars() ? 'Продолжить' : 'Играть';
  show('menu');
}

function map() {
  const box = $('#chapters'), next = nextLevel();
  box.innerHTML = '';
  CHAPTERS.forEach((ch, ci) => {
    const lv = LEVELS.filter(L => L.chapter === ci);
    const got = lv.reduce((a, L) => a + starsOf(L.n), 0);
    const sec = document.createElement('section');
    sec.className = `chapter ch${ci}` + (unlocked(lv[0].n) ? '' : ' locked');
    sec.style.setProperty('--ch', CH_COLORS[ci]);
    const done = lv.filter(L => starsOf(L.n)).length;
    sec.innerHTML = `<header>${chi(ci)}<h3><small>Глава ${ci + 1}</small>${ch.name}</h3><span class="got">★ ${got}/30</span></header>
      <div class="progress"><i style="width:${done * 10}%"></i></div>
      <p>${ch.about}</p><button class="how" data-how>Как играть в этой главе?</button><div class="levels"></div>`;
    sec.querySelector('[data-how]').onclick = () => rulesCard(ci);
    const grid = sec.querySelector('.levels');
    for (const L of lv) {
      const b = document.createElement('button'), s = starsOf(L.n), open = unlocked(L.n);
      b.className = 'lv' + (!open ? ' lock' : L.n === next && !s ? ' next' : s === 3 ? ' done3' : '');
      b.innerHTML = open ? `${L.n}<span class="st">${'<i>★</i>'.repeat(s)}${'★'.repeat(3 - s)}</span>` : '🔒';
      b.setAttribute('aria-label', open ? `Уровень ${L.n}, звёзд: ${s}` : `Уровень ${L.n} закрыт`);
      b.onclick = () => {
        if (!open) { b.classList.remove('shake'); void b.offsetWidth; b.classList.add('shake'); sfx.bad(); toast(`Сначала пройдите уровень ${nextLevel()}`); return; }
        start(L.n);
      };
      grid.append(b);
    }
    box.append(sec);
  });
  $('#map-stars').textContent = `★ ${totalStars()} / ${MAX_STARS}`;
  setChapterColor(LEVELS[next - 1].chapter); setTheme(null);
  show('map');
  const cur = box.querySelector('.lv.next');
  if (cur) cur.scrollIntoView({ block: 'center' });
}

// ---------- the game screen ----------
let game = null, level = null, hints = HINTS, hammers = HAMMERS, shuffles = SHUFFLES, busy = false, hammerMode = false;
let mode = 'level';                                    // 'level', 'marathon' or 'daily'
const els = new Map();                                 // tile id → element
let cellsEls = [];

function sizeBoard() {
  const w = Math.min($('#app').clientWidth - 28 - 16, 480);
  const h = window.innerHeight - 330;                  // room for the bars above and the tools below
  const cell = Math.max(38, Math.floor(Math.min(w, Math.max(h, 300)) / N));
  document.documentElement.style.setProperty('--cell', cell + 'px');
  return cell;
}
let CELL = sizeBoard();
window.addEventListener('resize', () => { CELL = sizeBoard(); if (game) drawPath(); });

function start(n) { mode = 'level'; begin(LEVELS[n - 1]); }
function startDaily() { mode = 'daily'; begin(dailyLevel(), dayNum()); }
function startMarathon() {
  mode = 'marathon';
  begin({ n: 0, chapter: 0, k: 0, rule: 'sum', target: 12, moves: 30, goals: {}, ice: null, stones: null, locks: null, timer: 0, marathon: true });
}
const again = () => mode === 'marathon' ? startMarathon() : mode === 'daily' ? startDaily() : start(level.n);

function setRule() {
  $('#rule-op').textContent = OP[level.rule];
  $('#rule-num').textContent = level.target;
  $('#rule-name').textContent = ruleTitle(level);
  $('#rule-desc').textContent = DESC[level.rule](level.target);
  $('#rule').title = RULES[level.rule].text(level.target);
}

function begin(L, seed) {
  level = L;
  game = new Game(level, seed);
  hints = HINTS; hammers = HAMMERS; shuffles = SHUFFLES; busy = false; sel = []; setHammer(false);
  window.summa.game = game;
  $('#lvl-n').textContent = level.n;
  $('#lvl-title').firstChild.textContent = mode === 'marathon' ? 'Марафон' : mode === 'daily' ? 'Задача дня · ' : 'Уровень ';
  $('#lvl-n').hidden = mode === 'marathon';
  $('#lvl-ch').textContent = mode === 'marathon' ? `Рекорд: ${save.marathon}` : `Глава ${level.chapter + 1} · ${CHAPTERS[level.chapter].name}`;
  setRule();
  setChapterColor(level.chapter); setTheme(level.chapter);
  lastGoals = '';
  $('#tiles').innerHTML = ''; els.clear();
  $('#cells').innerHTML = '';
  cellsEls = [];
  for (let i = 0; i < N * N; i++) { const d = document.createElement('div'); d.className = 'cell'; $('#cells').append(d); cellsEls.push(d); }
  show('game');
  CELL = sizeBoard();
  render({ fresh: true });
  updateHud();
  drawPath();
  // the first visit to a chapter opens with a card explaining its rules
  const intro = mode !== 'marathon' && !save.seen[level.chapter];
  openCard(mode === 'marathon' ? marathonIntro() : introHtml(intro), card => {
    card.querySelector('[data-go]').onclick = () => { closeCard(); save.seen[level.chapter] = true; store(); };
  });
}

function introHtml(chapterIntro) {
  const ch = CHAPTERS[level.chapter], rule = RULES[level.rule];
  const goals = game.goals().map(g => `<li>${goalIcon(g)}${goalText(g, true)}</li>`).join('');
  const how = level.chapter === 0 && chapterIntro
    ? `<p>Проведите пальцем (или мышкой) по соседним плиткам — по горизонтали, вертикали или диагонали. Отпустите, когда условие выполнено.</p>
       <p>Цепочка из 5+ плиток оставляет <b>бомбу</b>: возьмите её в цепочку, и она взорвёт всё вокруг. Плитки «×2» удваивают очки.</p>` : '';
  const kicker = mode === 'daily' ? `Задача дня · ${today().split('-').reverse().join('.')}`
    : chapterIntro ? `Новая глава · ${level.chapter + 1}` : `Глава ${level.chapter + 1} · уровень ${level.k + 1} из 10`;
  return `${chi(level.chapter)}<p class="kicker">${kicker}</p>
    <h2>${chapterIntro ? ch.name : mode === 'daily' ? `Уровень ${level.n}` : `Уровень ${level.n}`}</h2>
    ${chapterIntro ? demoHtml(level.chapter) : ''}${how}
    ${mode === 'daily' ? '<p>Одинаковое поле у всех игроков сегодня. Завтра — новая задача.</p>' : ''}
    <div class="rule-box"><div class="target"><i>${OP[level.rule]}</i><b>${level.target}</b></div><span>${rule.text(level.target)}</span></div>
    <ul>${goals}</ul>
    <p>Ходов на уровень: <b>${level.moves}</b></p>
    <div class="actions"><button class="btn" data-go>Начать</button></div>`;
}

function marathonIntro() {
  return `<span class="chi c0">∞</span><p class="kicker">Особый режим</p><h2>Марафон</h2>
    <p>30 ходов, правило — сумма. После каждой цепочки цель меняется на новое число от 10 до 16. Целей нет: набирайте как можно больше очков.</p>
    <p>Длинные цепочки, бомбы и плитки «×2» — ваш путь к рекорду.</p>
    <div class="stats"><div><small>Ходов</small><b>30</b></div><div><small>Рекорд</small><b>${save.marathon}</b></div></div>
    <div class="actions"><button class="btn" data-go>Начать</button></div>`;
}
function rulesCard(ci = level.chapter) {
  const ch = CHAPTERS[ci], L = LEVELS.find(x => x.chapter === ci);
  openCard(`${chi(ci)}<p class="kicker">Глава ${ci + 1} · правила</p><h2>${ch.name}</h2>${demoHtml(ci)}
    <ul class="tips">
      <li><span class="gi tip-i">⇄</span>Цепочку можно вести в 8 сторон, в том числе по диагонали. Провели лишнее — вернитесь назад.</li>
      <li><span class="gi tip-i">💥</span>Цепочка из ${L.rule === 'prod' ? 4 : 5}+ плиток оставляет бомбу — она взрывает всё вокруг.</li>
      <li><span class="gi tip-i">🔨</span>Молоток и «Перемешать» — по одному на уровень, ход не тратят.</li>
    </ul>
    <div class="actions"><button class="btn" data-go>Понятно</button></div>`, card => { card.querySelector('[data-go]').onclick = closeCard; });
}

function goalText(g, long = false) {
  switch (g.kind) {
    case 'score': return long ? `Набрать ${g.need} очков` : `${Math.min(g.have, g.need)}/${g.need}`;
    case 'digit': return long ? `Убрать ${g.need} плиток с цифрой ${g.v}` : `${Math.min(g.have, g.need)}/${g.need}`;
    case 'ice': return long ? `Разбить весь лёд (${g.left})` : `${g.left}`;
    case 'stones': return long ? `Разбить все камни (${g.left})` : `${g.left}`;
    case 'gems': return long ? `Опустить на дно ${g.need} кристалл${g.need < 5 ? 'а' : 'ов'}` : `${g.have}/${g.need}`;
    case 'locks': return long ? `Открыть все замки (${g.left})` : `${g.left}`;
    case 'timers': return long ? `Обезвредить часовые бомбы: ${g.need}` : `${Math.min(g.have, g.need)}/${g.need}`;
  }
}
const goalIcon = g => g.kind === 'score' ? '<span class="gi score">★</span>'
  : g.kind === 'digit' ? `<span class="gi digit">${g.v}</span>`
  : g.kind === 'ice' ? '<span class="gi ice"></span>'
  : g.kind === 'stones' ? '<span class="gi stone"></span>'
  : g.kind === 'locks' ? '<span class="gi lock"></span>'
  : g.kind === 'timers' ? '<span class="gi timer">⏱</span>'
  : '<span class="gi gem"></span>';

let lastGoals = '';
function updateHud() {
  $('#moves').textContent = game.moves;
  $('#moves-bar').style.strokeDashoffset = (125.7 * (1 - game.moves / level.moves)).toFixed(1);
  $('#moves-box').classList.toggle('low', game.moves <= 3 && !game.won());
  const sc = $('#score');
  if (sc.textContent !== String(game.score)) { sc.textContent = game.score; sc.classList.remove('up'); void sc.offsetWidth; sc.classList.add('up'); }
  $('#hint-n').textContent = hints;
  $('#hint').disabled = !hints;
  $('#hammer-n').textContent = hammers;
  $('#hammer').disabled = !hammers && !hammerMode;
  $('#shuffle-n').textContent = shuffles;
  $('#shuffle').disabled = !shuffles;
  $('#sound-i').textContent = save.sound ? '🔊' : '🔇';
  $('#sound').setAttribute('aria-label', save.sound ? 'Выключить звук' : 'Включить звук');
  const list = game.goals();
  if (mode === 'marathon') list.push({ kind: 'score', have: game.score, need: Math.max(save.marathon, 1), done: false, rec: true });
  const sig = JSON.stringify(list);
  if (sig === lastGoals) return;
  const old = lastGoals ? JSON.parse(lastGoals) : [];
  lastGoals = sig;
  $('#goals').innerHTML = list.map((g, i) => {
    const changed = old[i] && JSON.stringify(old[i]) !== JSON.stringify(g);
    if (g.rec) return `<li class="goal" title="Рекорд марафона">${goalIcon(g)}<span>рекорд ${save.marathon}</span></li>`;
    return `<li class="goal${g.done ? ' done' : ''}" title="${goalText(g, true)}">${goalIcon(g).replace('class="gi', `class="gi${changed ? ' bump' : ''}`)}<span>${goalText(g)}</span></li>`;
  }).join('');
}

// draws every tile at its place; new tiles fall from above their column
function render({ fresh = false, gone = new Set() } = {}) {
  const seen = new Set();
  for (let c = 0; c < N; c++) {
    let stretchTop = 0;                                // tallest drop among new tiles of the current stretch
    for (let r = N - 1; r >= 0; r--) {
      const t = game.board[r][c];
      if (!t) continue;
      if (t.t === 'stone') { stretchTop = 0; }
      seen.add(t.id);
      let el = els.get(t.id);
      const isNew = !el;
      if (isNew) {
        el = document.createElement('div');
        el.innerHTML = '<div class="face"></div>';
        els.set(t.id, el);
        $('#tiles').append(el);
      }
      el.className = 'tile ' + t.t + (t.bomb ? ' bomb' : '') + (t.lock ? ' lock' : '') + (t.timer ? ` timer${t.timer <= 2 ? ' urgent' : ''}` : '')
        + (t.t === 'stone' ? ` hp${t.hp}${t.hp < (el.dataset.hp0 || t.hp) ? ' cracked' : ''}` : '');
      if (t.t === 'stone' && !el.dataset.hp0) el.dataset.hp0 = t.hp;
      const face = el.firstChild;
      if (t.t === 'num') {
        el.dataset.v = t.v;
        face.innerHTML = t.v + (t.x2 ? '<span class="x2">×2</span>' : '') + (t.timer ? `<span class="tm">${t.timer}</span>` : '') + (t.lock ? '<span class="lk"></span>' : '');
      } else face.textContent = '';
      el.style.setProperty('--c', c);
      if (isNew && t.from && !fresh) {
        if (!stretchTop) {                             // the highest new tile in this stretch has the largest `from`
          let rr = r, top = t.from;
          while (rr - 1 >= 0 && game.board[rr - 1][c]?.from) top = Math.max(top, game.board[--rr][c].from);
          stretchTop = top;
        }
        el.classList.add('nomove');
        el.style.setProperty('--y', r - stretchTop - .3);
        el.getBoundingClientRect();                    // apply the start position before moving
        el.classList.remove('nomove');
      } else if (isNew && !fresh) {
        el.classList.add('born');                     // a bomb appearing where a chain ended
      } else if (isNew) {
        el.classList.add('nomove');
      }
      const y0 = parseFloat(el.style.getPropertyValue('--y'));
      const dist = isNaN(y0) ? 0 : Math.abs(r - y0);
      el.style.setProperty('--dur', (0.16 + dist * 0.07).toFixed(2) + 's');
      el.style.setProperty('--y', r);
      el.dataset.r = r; el.dataset.c = c;
      delete t.from;
    }
  }
  if (fresh) requestAnimationFrame(() => els.forEach(el => el.classList.remove('nomove')));
  for (const [id, el] of els) {
    if (seen.has(id)) continue;
    els.delete(id);
    el.classList.add(gone.has(id) ? 'got' : 'gone');
    setTimeout(() => el.remove(), 480);
  }
  // ice under the tiles
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
    const d = cellsEls[r * N + c], ice = game.ice[r][c];
    const was = d.classList.contains('ice2') ? 2 : d.classList.contains('ice1') ? 1 : 0;
    d.className = 'cell' + (ice ? ` ice${ice}` : '');
    if (was > ice && !fresh) { d.classList.add('crack'); }
  }
}

// ---------- drawing a chain with a finger or the mouse ----------
let sel = [], drawing = false;
const elAt = p => els.get(game.board[p.r][p.c]?.id);

function cellFrom(e) {
  const box = $('#board').getBoundingClientRect();
  const x = (e.clientX - box.left) / CELL, y = (e.clientY - box.top) / CELL;
  const c = Math.floor(x), r = Math.floor(y);
  if (r < 0 || c < 0 || r >= N || c >= N) return null;
  const dx = x - c - .5, dy = y - r - .5;
  if (dx * dx + dy * dy > .42 * .42) return null;      // only near the centre, so diagonals are easy to draw
  return { r, c };
}
const near = (a, b) => Math.abs(a.r - b.r) <= 1 && Math.abs(a.c - b.c) <= 1;

function pick(p) {
  const tile = game.board[p.r][p.c];
  if (!tile || tile.t !== 'num') return;
  if (tile.lock) { if (!pick.warned) { toast('Плитка под замком — откройте её цепочкой рядом'); pick.warned = true; } return; }
  const i = sel.findIndex(q => q.r === p.r && q.c === p.c);
  if (i >= 0 && i === sel.length - 2) { elAt(sel.pop())?.classList.remove('sel', 'good'); sfx.pick(sel.length); return markSel(); }
  if (i >= 0) return;
  if (sel.length && !near(sel[sel.length - 1], p)) return;
  sel.push(p);
  sfx.pick(sel.length);
  vibrate(6);
  markSel();
}
function markSel() {
  const vals = sel.map(p => game.board[p.r][p.c].v);
  const ok = game.ruleOk(vals);
  for (const p of sel) { const el = elAt(p); el?.classList.add('sel'); el?.classList.toggle('good', ok); }
  const run = $('#running');
  if (!sel.length) { run.textContent = ''; run.className = 'running'; }
  else {
    const v = game.running(sel), t = level.target, rule = level.rule;
    if (rule === 'mult') run.innerHTML = `${v}<small>${v % t ? `ост. ${v % t}` : 'делится'}</small>`;
    else if (rule === 'ladder') run.innerHTML = `${v}<small>из ${t}+</small>`;
    else run.textContent = v;
    const broken = rule === 'ladder' && !ladderSoFar(vals);
    const over = rule === 'sum' ? v > t : rule === 'prod' ? v > t || t % v : broken;
    run.className = 'running' + (ok ? ' ok' : over ? ' over' : '');
  }
  $('#line').classList.toggle('ok', ok);
  drawPath();
}
function ladderSoFar(vals) {                         // are the digits drawn so far still a ladder?
  if (vals.length < 2) return true;
  const d = vals[1] - vals[0];
  return Math.abs(d) === 1 && vals.every((v, i) => !i || v - vals[i - 1] === d);
}
function drawPath() {
  const pts = sel.map(p => `${(p.c + .5) * CELL},${(p.r + .5) * CELL}`).join(' ');
  $('#path').setAttribute('points', pts);
  $('#dots').innerHTML = sel.map(p => `<circle cx="${(p.c + .5) * CELL}" cy="${(p.r + .5) * CELL}" r="${CELL * .09}" />`).join('');
  $('#line').setAttribute('viewBox', `0 0 ${CELL * N} ${CELL * N}`);
}
function clearSel() {
  for (const el of els.values()) el.classList.remove('sel', 'good');
  sel = []; markSel();
}

const board = $('#board');
board.addEventListener('pointerdown', e => {
  if (busy || !game || game.won() || game.lost()) return;
  clearHint();
  if (hammerMode) return useHammer(e);
  const p = cellFrom(e);
  if (!p) return;
  drawing = true;
  try { board.setPointerCapture(e.pointerId); } catch { /* synthetic events */ }
  clearSel(); pick(p);
});
board.addEventListener('pointermove', e => {
  if (!drawing) return;
  const list = e.getCoalescedEvents?.();
  for (const ev of list?.length ? list : [e]) { const p = cellFrom(ev); if (p) pick(p); }
});
const finish = () => {
  if (!drawing) return;
  drawing = false;
  if (sel.length < 2) return clearSel();
  submit(sel.slice());
};
board.addEventListener('pointerup', finish);
board.addEventListener('pointercancel', () => { drawing = false; clearSel(); });

function submit(path) {
  if (!game.valid(path)) {
    sfx.bad();
    board.classList.remove('shake'); void board.offsetWidth; board.classList.add('shake');
    const rule = level.rule, min = minOf(level);
    if (path.length < min) toast(`Нужно минимум ${min} плитки`);
    else if (rule === 'ladder') toast('Цифры должны идти подряд: 3-4-5 или 7-6-5');
    else if (rule === 'sum') toast(`Сумма ${game.running(path)}, а нужно ${level.target}`);
    else if (rule === 'prod') toast(`Произведение ${game.running(path)}, а нужно ${level.target}`);
    else toast(`${game.running(path)} не делится на ${level.target}`);
    return clearSel();
  }
  const gemsBefore = game.gems;
  const gemIds = new Set(game.board.flat().filter(t => t?.t === 'gem').map(t => t.id));
  const stonesHp = new Map(game.board.flat().filter(t => t?.t === 'stone').map(t => [t.id, t.hp]));
  const last = path[path.length - 1];
  const colors = path.map(p => getComputedStyle(elAt(p).firstChild).backgroundColor);
  const ev = game.play(path);
  path.forEach((p, i) => shards(p, colors[i], 6));
  busy = true;
  clearSel();
  // effects
  sfx.ok(ev.n);
  float(`+${ev.gained}${ev.x2 ? ' ×2' : ''}`, last);
  for (const b of ev.blasts) blast(b);
  if (ev.blasts.length) {
    sfx.boom(); vibrate([30, 30, 40]);
    board.classList.remove('quake'); void board.offsetWidth; board.classList.add('quake');
    for (const b of ev.blasts) for (let dr = -1; dr <= 1; dr++) for (let dc = -1; dc <= 1; dc++) shards({ r: b.r + dr, c: b.c + dc }, '#ffc21a', 3);
  } else vibrate(15);
  const words = ['', '', '', '', 'Хорошо!', 'Отлично!', 'Супер!', 'Невероятно!'];
  if (ev.n >= 4 || ev.blasts.length) combo(ev.blasts.length > 1 ? 'Цепная реакция!' : ev.blasts.length ? 'Бабах!' : words[Math.min(ev.n, 7)]);
  render({ gone: gemIds });
  for (const [id, hp] of stonesHp) {
    const el = els.get(id), t = game.board.flat().find(x => x?.id === id);
    if (el && t && t.hp < hp) el.classList.add('hit');
  }
  if (game.gems > gemsBefore) { sfx.gem(); toast(game.gems - gemsBefore > 1 ? 'Кристаллы на дне!' : 'Кристалл на дне!'); }
  else if (ev.bomb) toast('Бомба готова!');
  else if (ev.shuffled) toast('Ходов не было — перемешали');
  for (const p of ev.rescued || []) { const el = elAt(p); if (el) { el.classList.remove('flip'); void el.offsetWidth; el.classList.add('flip'); } }
  if (ev.unlocked.length) {
    sfx.unlock();
    for (const p of ev.unlocked) { const el = elAt(p); if (el) el.classList.add('opened'); shards(p, '#5b6478', 4); }
    if (!game.won()) toast(ev.unlocked.length > 1 ? `Открыто замков: ${ev.unlocked.length}` : 'Замок открыт!');
  }
  if (ev.defused && !game.won()) toast(ev.defused > 1 ? 'Бомбы обезврежены!' : 'Бомба обезврежена!');
  if (game.board.flat().some(t => t?.timer && t.timer <= 2) && !ev.boom) sfx.tick();
  if (ev.target) { setRule(); const tg = $('#rule-target'); tg.classList.remove('bump'); void tg.offsetWidth; tg.classList.add('bump'); }
  updateHud();
  setTimeout(() => {
    busy = false;
    if (game.won()) win(); else if (game.lost()) lose();
  }, ev.boom ? 700 : 420);
  if (ev.boom) {
    const el = els.get(ev.boomAt);
    if (el) { el.classList.add('exploding'); const r = +el.dataset.r, c = +el.dataset.c; setTimeout(() => { blast({ r, c }); shards({ r, c }, '#ff5a3c', 14); sfx.boom(); board.classList.add('quake'); }, 250); }
  }
}

// ---------- boosters ----------
function setHammer(on) {
  hammerMode = on;
  board.classList.toggle('hammering', on);
  $('#hammer').classList.toggle('active', on);
}
function useHammer(e) {
  const box = board.getBoundingClientRect();
  const r = Math.floor((e.clientY - box.top) / CELL), c = Math.floor((e.clientX - box.left) / CELL);
  const t = game.board[r]?.[c];
  if (!t || t.t === 'gem') return toast('Молотком можно разбить плитку или камень');
  const color = getComputedStyle(els.get(t.id).firstChild).backgroundColor;
  const ev = game.hammer(r, c);
  if (!ev) return;
  hammers--; setHammer(false);
  sfx.hammer(); vibrate(25);
  shards({ r, c }, color, 10); blast({ r, c });
  board.classList.remove('quake'); void board.offsetWidth; board.classList.add('quake');
  render();
  if (ev.shuffled) toast('Ходов не было — перемешали');
  updateHud();
  if (game.won()) { busy = true; setTimeout(() => { busy = false; win(); }, 420); }
}
$('#hammer').onclick = () => {
  if (busy || !game || game.won() || game.lost()) return;
  if (hammerMode) return setHammer(false);
  if (!hammers) return;
  clearHint(); clearSel(); setHammer(true);
  toast('Нажмите на плитку или камень');
};
$('#shuffle').onclick = () => {
  if (busy || !shuffles || !game || game.won() || game.lost()) return;
  clearHint(); clearSel(); setHammer(false);
  game.shuffle(); shuffles--;
  sfx.ok(4);
  render();
  for (const el of els.values()) { el.classList.remove('flip'); void el.offsetWidth; el.classList.add('flip'); }
  updateHud();
};
$('#rules').onclick = () => { if (!busy) rulesCard(); };

function float(text, p) {
  const d = document.createElement('div');
  d.className = 'float'; d.textContent = text;
  d.style.left = (p.c + .5) * CELL + 'px'; d.style.top = (p.r + .5) * CELL + 'px';
  $('#fx').append(d); setTimeout(() => d.remove(), 950);
}
function shards(p, color, n) {
  if (p.r < 0 || p.c < 0 || p.r >= N || p.c >= N) return;
  for (let i = 0; i < n; i++) {
    const d = document.createElement('i'), a = Math.random() * Math.PI * 2, dist = CELL * (.5 + Math.random() * .9);
    d.className = 'shard';
    d.style.background = color;
    d.style.left = (p.c + .5) * CELL + 'px'; d.style.top = (p.r + .5) * CELL + 'px';
    d.style.setProperty('--dx', Math.cos(a) * dist + 'px'); d.style.setProperty('--dy', Math.sin(a) * dist + 'px');
    d.style.setProperty('--rot', (Math.random() * 540 - 270) + 'deg');
    $('#fx').append(d); setTimeout(() => d.remove(), 720);
  }
}
function combo(text) {
  const box = $('#combo');
  box.innerHTML = `<span>${text}</span>`;
  clearTimeout(combo.t); combo.t = setTimeout(() => { box.innerHTML = ''; }, 1000);
}
function confetti() {
  const box = $('#confetti'), cols = ['#ff5a3c', '#ffc21a', '#2fbf71', '#1e9be8', '#a560e8', '#e8559e'];
  box.innerHTML = '';
  for (let i = 0; i < 90; i++) {
    const d = document.createElement('i');
    d.style.left = Math.random() * 100 + '%';
    d.style.background = cols[i % cols.length];
    d.style.setProperty('--dx', (Math.random() * 200 - 100) + 'px');
    d.style.setProperty('--rot', (Math.random() * 1080 - 540) + 'deg');
    d.style.animationDuration = 1.8 + Math.random() * 1.8 + 's';
    d.style.animationDelay = Math.random() * .5 + 's';
    if (i % 3 === 0) d.style.borderRadius = '50%';
    box.append(d);
  }
  setTimeout(() => { box.innerHTML = ''; }, 4500);
}
function blast(p) {
  const d = document.createElement('div');
  d.className = 'blast';
  d.style.left = (p.c + .5) * CELL + 'px'; d.style.top = (p.r + .5) * CELL + 'px';
  $('#fx').append(d); setTimeout(() => d.remove(), 500);
}
let toastTimer = 0;
function toast(text) {
  const t = $('#toast');
  t.textContent = text; t.classList.add('show');
  clearTimeout(toastTimer); toastTimer = setTimeout(() => t.classList.remove('show'), 1500);
}

// ---------- hints ----------
let hintTimer = 0;
function clearHint() { clearTimeout(hintTimer); for (const el of els.values()) el.classList.remove('hint'); }
$('#hint').onclick = () => {
  if (!hints || busy || game.won() || game.lost()) return;
  const p = best(game);
  if (!p) return;
  hints--; updateHud(); clearHint();
  for (const q of p) elAt(q)?.classList.add('hint');
  hintTimer = setTimeout(clearHint, 2600);
};

// ---------- end of a level ----------
function win() {
  if (mode === 'daily') return dailyWin();
  const s = game.stars(), n = level.n;
  const first = !starsOf(n);
  save.stars[n] = Math.max(starsOf(n), s);
  save.best[n] = Math.max(save.best[n] || 0, game.score);
  store();
  sfx.win();
  const last = n === LEVELS.length;
  const chapterDone = level.k === 9 && first;
  confetti();
  const titles = ['Пройдено!', 'Хорошо!', 'Отлично!', 'Великолепно!'];
  openCard(`<p class="kicker">Уровень ${n}</p>
    <h2>${last ? 'Игра пройдена!' : chapterDone ? `Глава «${CHAPTERS[level.chapter].name}» пройдена!` : titles[s]}</h2>
    <div class="big-stars">${[1, 2, 3].map(i => `<span class="${i <= s ? 'on' : ''}">★</span>`).join('')}</div>
    <div class="stats"><div><small>Очки</small><b>${game.score}</b></div><div><small>Ходов осталось</small><b>${game.moves}</b></div><div><small>Рекорд</small><b>${save.best[n]}</b></div></div>
    ${s < 3 ? '<p class="tip">Три звезды — если останется хотя бы 30% ходов.</p>' : ''}
    <div class="actions">
      ${last ? '' : '<button class="btn" data-next>Дальше →</button>'}
      <button class="btn ghost" data-again>Ещё раз</button>
      <button class="btn ghost" data-map>К уровням</button>
    </div>`, card => {
    card.querySelector('[data-next]')?.addEventListener('click', () => { closeCard(); start(n + 1); });
    card.querySelector('[data-again]').onclick = () => { closeCard(); start(n); };
    card.querySelector('[data-map]').onclick = () => { closeCard(); map(); };
  });
}
function dailyWin() {
  const s = game.stars(), d = today();
  save.daily[d] = Math.max(save.daily[d] || 0, s);
  store(); sfx.win(); confetti();
  openCard(`<p class="kicker">Задача дня</p><h2>Решено!</h2>
    <div class="big-stars">${[1, 2, 3].map(i => `<span class="${i <= s ? 'on' : ''}">★</span>`).join('')}</div>
    <div class="stats"><div><small>Очки</small><b>${game.score}</b></div><div><small>Ходов осталось</small><b>${game.moves}</b></div><div><small>Решено дней</small><b>${Object.keys(save.daily).length}</b></div></div>
    <p class="tip">Новая задача появится завтра.</p>
    <div class="actions"><button class="btn" data-menu>В меню</button><button class="btn ghost" data-again>Ещё раз</button></div>`, card => {
    card.querySelector('[data-menu]').onclick = () => { closeCard(); menu(); };
    card.querySelector('[data-again]').onclick = () => { closeCard(); startDaily(); };
  });
}
function marathonEnd() {
  const rec = game.score > save.marathon;
  const old = save.marathon;
  if (rec) { save.marathon = game.score; store(); sfx.win(); confetti(); } else sfx.lose();
  openCard(`<span class="chi c0">∞</span><p class="kicker">Марафон окончен</p><h2>${rec ? 'Новый рекорд!' : 'Ходы закончились'}</h2>
    <div class="stats"><div><small>Очки</small><b>${game.score}</b></div><div><small>${rec ? 'Прошлый рекорд' : 'Рекорд'}</small><b>${rec ? old : save.marathon}</b></div></div>
    <p class="tip">${rec ? 'Попробуйте побить его ещё раз.' : `До рекорда не хватило ${save.marathon - game.score} очков.`}</p>
    <div class="actions"><button class="btn" data-again>Ещё раз</button><button class="btn ghost" data-menu>В меню</button></div>`, card => {
    card.querySelector('[data-again]').onclick = () => { closeCard(); startMarathon(); };
    card.querySelector('[data-menu]').onclick = () => { closeCard(); menu(); };
  });
}
function lose() {
  if (mode === 'marathon') return marathonEnd();
  sfx.lose();
  const boom = game.boom;
  const list = game.goals().map(g => `<li class="${g.done ? 'done' : 'miss'}">${goalIcon(g)}<span>${goalText(g, true).replace(/\s\(\d+\)$/, '')}${g.done ? ' ✓' : ` — ${g.left !== undefined ? `осталось ${g.left}` : `${g.have} из ${g.need}`}`}</span></li>`).join('');
  openCard(`<p class="kicker">Уровень ${level.n}</p>
    <h2>${boom ? 'Бомба взорвалась!' : 'Ходы закончились'}</h2>
    <p>${boom ? 'Счётчик часовой бомбы дошёл до нуля. Убирайте плитки с таймером раньше — особенно красные.' : 'Совсем чуть-чуть не хватило — попробуйте ещё раз.'}</p>
    <ul>${list}</ul>
    <p class="tip">Совет: длинные цепочки дают бомбы, а молоток (🔨) выручает в трудную минуту.</p>
    <div class="actions">
      <button class="btn" data-again>Ещё раз</button>
      <button class="btn ghost" data-map>К уровням</button>
    </div>`, card => {
    card.querySelector('[data-again]').onclick = () => { closeCard(); again(); };
    card.querySelector('[data-map]').onclick = () => { closeCard(); mode === 'daily' ? menu() : map(); };
  });
}

// ---------- buttons ----------
$('#marathon').onclick = startMarathon;
$('#daily').onclick = startDaily;
$('#play').onclick = () => { const n = nextLevel(); totalStars() ? map() : start(n); };
$('#map-back').onclick = menu;
$('#to-map').onclick = () => { clearHint(); setHammer(false); mode === 'level' ? map() : menu(); };
$('#restart').onclick = () => { if (!busy) again(); };
$('#sound').onclick = () => { save.sound = !save.sound; store(); updateHud(); if (save.sound) sfx.pick(3); };
document.addEventListener('keydown', e => {
  if (e.key === 'Escape' && !$('#overlay').hidden) $('#overlay [data-go], #overlay [data-map]')?.click();
});

// ---------- the app: offline cache and install button ----------
const nativeApp = !!window.Capacitor?.isNativePlatform?.();          // inside the Android or iOS app
if (!nativeApp && 'serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => { /* no offline mode */ });
let installEvent = null;
const standalone = () => matchMedia('(display-mode: standalone)').matches || navigator.standalone;
const isIOS = /iPhone|iPad|iPod/.test(navigator.userAgent);
window.addEventListener('beforeinstallprompt', e => { e.preventDefault(); installEvent = e; $('#install').hidden = false; });
window.addEventListener('appinstalled', () => { $('#install').hidden = true; toast('Игра установлена!'); });
if (isIOS && !standalone() && !nativeApp) $('#install').hidden = false;
const APK_RELEASED = false;   // turn on once the signed .apk is published on the Releases page
if (APK_RELEASED && /Android/.test(navigator.userAgent) && !standalone() && !nativeApp) $('#apk').hidden = false;
$('#install').onclick = async () => {
  if (installEvent) { installEvent.prompt(); const r = await installEvent.userChoice; if (r.outcome === 'accepted') $('#install').hidden = true; installEvent = null; return; }
  openCard(`<span class="chi c0">📲</span><p class="kicker">Установка</p><h2>Сумма на телефоне</h2>
    <ul class="tips">
      <li><span class="gi tip-i">1</span>Откройте игру в Safari и нажмите кнопку «Поделиться» (квадрат со стрелкой).</li>
      <li><span class="gi tip-i">2</span>Выберите «На экран Домой» и нажмите «Добавить».</li>
      <li><span class="gi tip-i">3</span>Иконка «Сумма» появится на главном экране. Игра работает и без интернета.</li>
    </ul>
    <div class="actions"><button class="btn" data-go>Понятно</button></div>`, card => { card.querySelector('[data-go]').onclick = closeCard; });
};

// hooks for automated tests
window.summa = { start, startMarathon, startDaily, rulesCard, map, menu, submit, get game() { return game; }, set game(g) { /* set by start */ }, save, LEVELS };
menu();

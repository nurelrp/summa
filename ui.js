// «Сумма»: screens, board drawing, input, sound and saved progress. The rules live in logic.js.
import { LEVELS, CHAPTERS, RULES, Game, N } from './logic.js';
import { best } from './tools/bot.mjs';

const $ = s => document.querySelector(s);
const CH_COLORS = ['#ff5a3c', '#5ec8f8', '#9aa3b0', '#ffc21a', '#a560e8', '#2fbf71'];
const HINTS = 3;
const CH_ICON = ['Σ', '', '', '×', '', '÷'];
const chi = (ci, extra = '') => `<span class="chi c${ci} ${extra}">${CH_ICON[ci]}</span>`;
const OP = { sum: 'Σ', prod: '×', mult: '÷' };
const DESC = {
  sum: () => 'сложите цифры цепочки',
  prod: () => 'перемножьте цифры цепочки',
  mult: () => 'сумма 3+ плиток без остатка',
};
const NAME = { sum: 'Сумма', prod: 'Произведение', mult: 'Кратность' };
const vibrate = ms => { try { if (navigator.userActivation?.hasBeenActive) navigator.vibrate?.(ms); } catch { /* not supported */ } };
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
  try { return { stars: {}, best: {}, seen: {}, sound: true, ...JSON.parse(localStorage.getItem(SAVE_KEY) || '{}') }; }
  catch { return { stars: {}, best: {}, seen: {}, sound: true }; }
})();
const store = () => { try { localStorage.setItem(SAVE_KEY, JSON.stringify(save)); } catch { /* private mode */ } };
const starsOf = n => save.stars[n] || 0;
const unlocked = () => true;                           // every level is open from the start
const totalStars = () => Object.values(save.stars).reduce((a, b) => a + b, 0);
const nextLevel = () => { for (const L of LEVELS) if (!starsOf(L.n)) return L.n; return 60; };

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
  $('#menu-stars').textContent = totalStars() ? `★ ${totalStars()} из 180` : '';
  $('#ch-row').innerHTML = CHAPTERS.map((_, i) => chi(i)).join('');
  setChapterColor(0);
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
      <p>${ch.about}</p><div class="levels"></div>`;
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
  $('#map-stars').textContent = `★ ${totalStars()} / 180`;
  setChapterColor(LEVELS[next - 1].chapter);
  show('map');
  const cur = box.querySelector('.lv.next');
  if (cur) cur.scrollIntoView({ block: 'center' });
}

// ---------- the game screen ----------
let game = null, level = null, hints = HINTS, busy = false;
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

function start(n) {
  level = LEVELS[n - 1];
  game = new Game(level);
  hints = HINTS; busy = false; sel = [];
  window.summa.game = game;
  $('#lvl-n').textContent = n;
  $('#lvl-ch').textContent = `Глава ${level.chapter + 1} · ${CHAPTERS[level.chapter].name}`;
  const rule = RULES[level.rule];
  $('#rule-op').textContent = OP[level.rule];
  $('#rule-num').textContent = level.target;
  $('#rule-name').textContent = level.rule === 'mult' ? `Кратно ${level.target}` : `${NAME[level.rule]} = ${level.target}`;
  $('#rule-desc').textContent = DESC[level.rule](level.target);
  $('#rule').title = rule.text(level.target);
  setChapterColor(level.chapter);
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
  // a new chapter (or level 1) opens with a card explaining it
  const firstOfChapter = level.k === 0;
  const intro = firstOfChapter && !save.seen[level.chapter];
  openCard(introHtml(intro), card => {
    card.querySelector('[data-go]').onclick = () => { closeCard(); save.seen[level.chapter] = true; store(); };
  });
}

function introHtml(chapterIntro) {
  const ch = CHAPTERS[level.chapter], rule = RULES[level.rule];
  const goals = game.goals().map(g => `<li>${goalIcon(g)}${goalText(g, true)}</li>`).join('');
  const how = level.n === 1
    ? `<p>Проведите пальцем (или мышкой) по соседним плиткам — по горизонтали, вертикали или диагонали. Отпустите, когда условие выполнено.</p>
       <p>Цепочка из 5+ плиток оставляет <b>бомбу</b>: возьмите её в цепочку, и она взорвёт всё вокруг. Плитки «×2» удваивают очки.</p>` : '';
  return `${chi(level.chapter)}<p class="kicker">${chapterIntro ? `Новая глава · ${level.chapter + 1}` : `Глава ${level.chapter + 1} · уровень ${level.k + 1} из 10`}</p>
    <h2>${chapterIntro ? ch.name : `Уровень ${level.n}`}</h2>
    ${chapterIntro ? `<p>${ch.about}</p>` : ''}${how}
    <div class="rule-box"><div class="target"><i>${OP[level.rule]}</i><b>${level.target}</b></div><span>${rule.text(level.target)}</span></div>
    <ul>${goals}</ul>
    <p>Ходов на уровень: <b>${level.moves}</b></p>
    <div class="actions"><button class="btn" data-go>Начать</button></div>`;
}

function goalText(g, long = false) {
  switch (g.kind) {
    case 'score': return long ? `Набрать ${g.need} очков` : `${Math.min(g.have, g.need)}/${g.need}`;
    case 'digit': return long ? `Убрать ${g.need} плиток с цифрой ${g.v}` : `${Math.min(g.have, g.need)}/${g.need}`;
    case 'ice': return long ? `Разбить весь лёд (${g.left})` : `${g.left}`;
    case 'stones': return long ? `Разбить все камни (${g.left})` : `${g.left}`;
    case 'gems': return long ? `Опустить на дно ${g.need} кристалл${g.need < 5 ? 'а' : 'ов'}` : `${g.have}/${g.need}`;
  }
}
const goalIcon = g => g.kind === 'score' ? '<span class="gi score">★</span>'
  : g.kind === 'digit' ? `<span class="gi digit">${g.v}</span>`
  : g.kind === 'ice' ? '<span class="gi ice"></span>'
  : g.kind === 'stones' ? '<span class="gi stone"></span>'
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
  $('#sound-i').textContent = save.sound ? '🔊' : '🔇';
  $('#sound').setAttribute('aria-label', save.sound ? 'Выключить звук' : 'Включить звук');
  const list = game.goals();
  const sig = JSON.stringify(list);
  if (sig === lastGoals) return;
  const old = lastGoals ? JSON.parse(lastGoals) : [];
  lastGoals = sig;
  $('#goals').innerHTML = list.map((g, i) => {
    const changed = old[i] && JSON.stringify(old[i]) !== JSON.stringify(g);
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
      el.className = 'tile ' + t.t + (t.bomb ? ' bomb' : '') + (t.t === 'stone' ? ` hp${t.hp}${t.hp < (el.dataset.hp0 || t.hp) ? ' cracked' : ''}` : '');
      if (t.t === 'stone' && !el.dataset.hp0) el.dataset.hp0 = t.hp;
      const face = el.firstChild;
      if (t.t === 'num') {
        el.dataset.v = t.v;
        face.innerHTML = t.v + (t.x2 ? '<span class="x2">×2</span>' : '');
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
    else run.textContent = v;
    const over = rule === 'sum' ? v > t : rule === 'prod' ? v > t || t % v : false;
    run.className = 'running' + (ok ? ' ok' : over ? ' over' : '');
  }
  $('#line').classList.toggle('ok', ok);
  drawPath();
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
    const rule = level.rule, min = RULES[rule].min;
    if (path.length < min) toast(`Нужно минимум ${min} плитки`);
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
  updateHud();
  setTimeout(() => {
    busy = false;
    if (game.won()) win(); else if (game.lost()) lose();
  }, 420);
}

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
  const s = game.stars(), n = level.n;
  const first = !starsOf(n);
  save.stars[n] = Math.max(starsOf(n), s);
  save.best[n] = Math.max(save.best[n] || 0, game.score);
  store();
  sfx.win();
  const last = n === 60;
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
function lose() {
  sfx.lose();
  const list = game.goals().map(g => `<li class="${g.done ? 'done' : 'miss'}">${goalIcon(g)}<span>${goalText(g, true).replace(/\s\(\d+\)$/, '')}${g.done ? ' ✓' : ` — ${g.left !== undefined ? `осталось ${g.left}` : `${g.have} из ${g.need}`}`}</span></li>`).join('');
  openCard(`<p class="kicker">Уровень ${level.n}</p>
    <h2>Ходы закончились</h2>
    <p>Совсем чуть-чуть не хватило — попробуйте ещё раз.</p>
    <ul>${list}</ul>
    <p class="tip">Совет: длинные цепочки дают бомбы, а бомбы расчищают углы.</p>
    <div class="actions">
      <button class="btn" data-again>Ещё раз</button>
      <button class="btn ghost" data-map>К уровням</button>
    </div>`, card => {
    card.querySelector('[data-again]').onclick = () => { closeCard(); start(level.n); };
    card.querySelector('[data-map]').onclick = () => { closeCard(); map(); };
  });
}

// ---------- buttons ----------
$('#play').onclick = () => { const n = nextLevel(); totalStars() ? map() : start(n); };
$('#map-back').onclick = menu;
$('#to-map').onclick = () => { clearHint(); map(); };
$('#restart').onclick = () => { if (!busy) start(level.n); };
$('#sound').onclick = () => { save.sound = !save.sound; store(); updateHud(); if (save.sound) sfx.pick(3); };
document.addEventListener('keydown', e => {
  if (e.key === 'Escape' && !$('#overlay').hidden) $('#overlay [data-go], #overlay [data-map]')?.click();
});

// hooks for automated tests
window.summa = { start, map, menu, submit, get game() { return game; }, set game(g) { /* set by start */ }, save, LEVELS };
menu();

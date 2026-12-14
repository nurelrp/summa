// Numo: screens, board drawing, input, sound, music and saved progress. The rules live in logic.js, the texts in i18n.js.
import { LEVELS, CHAPTERS, Game, N, rng, minLen, isMirror, RULE_KEYS, CUSTOM_LIMITS, ruleChapter, encodeLevel, decodeLevel, codeSeed } from './logic.js';
import { best } from './tools/bot.mjs';
import * as cloud from './cloud.js';
import { t, setLang, getLang, autoLang, chName, chAbout, ruleText, fmt } from './i18n.js';

const $ = s => document.querySelector(s);
const CH_COLORS = ['#ff5a3c', '#5ec8f8', '#9aa3b0', '#ffc21a', '#a560e8', '#2fbf71', '#5b6478', '#14b8a6', '#ff8a1f', '#e8457c', '#2d5bd8', '#65a30d', '#0891b2', '#c026d3', '#b45309'];
const HINTS = 3, HAMMERS = 1, SHUFFLES = 1, UNDOS = 1;
const CH_ICON = ['Σ', '', '', '×', '', '÷', '', '123', '', '±', '★', ':', '◎', '⇆', '♛'];
const chi = (ci, extra = '') => `<span class="chi c${ci} ${extra}">${CH_ICON[ci]}</span>`;
const OP = { sum: 'Σ', prod: '×', mult: '÷', ladder: '↗', alt: '±', div: ':', mirror: '⇆' };
const ruleTitle = L => t('ruleTitle.' + L.rule, L.target);
const MAX_STARS = LEVELS.length * 3;
const SITE = 'https://summa-ten.vercel.app';

// little pictures of each chapter's idea for the rules cards
const mt = (v, extra = '') => `<span class="mt${extra}" data-v="${v}">${v}${extra.includes('lock') ? '<i></i>' : ''}</span>`;
const BR = '<i class="br"></i>', NO = '<b class="no">✗</b>';
const DEMOS = [
  [mt(4, ' on'), '+', mt(5, ' on'), '+', mt(3, ' on'), '=', '<b class="ok">12 ✓</b>'],
  [mt(5, ' ice on'), mt(7, ' on'), '→', '<span class="mt empty"></span>'],
  [mt(6, ' on'), mt(6, ' on'), '<span class="mt stone"></span>', '→', '<span class="mt stone cracked"></span>'],
  [mt(2, ' on'), '×', mt(3, ' on'), '×', mt(4, ' on'), '=', '<b class="ok">24 ✓</b>'],
  ['<span class="mt gem"></span>', '<span class="down">↓</span>', mt(5, ' on'), mt(7, ' on')],
  [mt(4, ' on'), '+', mt(5, ' on'), '+', mt(6, ' on'), '=', '<b class="ok">15 ÷ 5 ✓</b>'],
  [mt(3, ' lock'), mt(4, ' on'), mt(8, ' on'), '→', mt(3)],
  [mt(3, ' on'), mt(4, ' on'), mt(5, ' on'), mt(6, ' on'), '<b class="ok">✓</b>', BR, mt(8, ' on'), mt(7, ' on'), mt(6, ' on'), '<b class="ok">✓</b>', BR, mt(3), mt(5), mt(6), NO, mt(4), mt(5), mt(4), NO],
  [mt(5, ' timer'), '<span class="down">→</span>', mt(5, ' timer t1')],
  [mt(7, ' on'), '−', mt(2, ' on'), '+', mt(4, ' on'), '=', '<b class="ok">9 ✓</b>'],
  ['<span class="mt ice">2</span>', '<span class="mt stone"></span>', mt(3, ' lock'), mt(5, ' timer'), '<span class="mt gem"></span>'],
  [mt(8, ' on'), ':', mt(2, ' on'), ':', mt(2, ' on'), '=', '<b class="ok">2 ✓</b>', BR, mt(2), ':', mt(8), NO],
  [mt(4, ' on portal'), '<span class="down">⇢</span>', mt(6, ' on portal'), '=', '<b class="ok">10 ✓</b>'],
  [mt(3, ' on'), mt(5, ' on'), mt(3, ' on'), '<b class="ok">11 ✓</b>', BR, mt(3), mt(5), mt(4), NO],
  [mt(8, ' on'), ':', mt(4, ' on'), BR, mt(3, ' on'), mt(6, ' on'), mt(3, ' on'), BR, '<span class="mt portal"></span>', '<span class="mt ice">2</span>', mt(5, ' timer')],
];
const demoHtml = ci => `<div class="demo"><div class="demo-row">${DEMOS[ci].join('')}</div><p>${t('demos')[ci]}</p></div>`;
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
const STATS0 = { chains: 0, bombs: 0, defused: 0, ice: 0, locks: 0, gems: 0, longest: 0, levelsWon: 0 };
const save = (() => {
  const base = {
    v: 2, stars: {}, best: {}, seen: {}, daily: {}, sound: true, music: false, vibrate: true, theme: 'auto', look: 'classic', lang: null,
    marathon: 0, endless: 0, endlessChains: 0, streak: { last: '', count: 0, best: 0 }, bonusHints: 0, bonusHammers: 0,
    coins: 0, skin: 'classic', skins: ['classic'], week: '', weekPts: 0, at: 0,
    missions: { day: '', have: [0, 0, 0], claimed: false }, stats: { ...STATS0 }, ach: {}, tutorial: false, name: '',
  };
  let s;
  try { s = JSON.parse(localStorage.getItem(SAVE_KEY) || '{}') || {}; } catch { s = {}; }
  const old = !s.v;
  if (old) {                                           // version 1: chapter «Плюс-минус» was inserted before the finale (91–100 → 101–110)
    for (const k of ['stars', 'best']) {
      const m = s[k] || {};
      for (let n = 100; n >= 91; n--) if (m[n] !== undefined) { m[n + 10] = m[n]; delete m[n]; }
      s[k] = m;
    }
    if (s.seen?.[9]) { s.seen[10] = true; delete s.seen[9]; }
    s.v = 2;
  }
  const out = { ...base, ...s };
  if (s.v && s.coins === undefined) out.coins = Object.values(out.stars).reduce((a, b) => a + b, 0) * 5;   // coins came in 1.4: 5 for every star won before
  for (const k of ['streak', 'missions', 'stats']) out[k] = { ...base[k], ...(s[k] || {}) };
  if (old) try { localStorage.setItem(SAVE_KEY, JSON.stringify(out)); } catch { /* private mode */ }
  return out;
})();
const store = () => {
  save.at = Date.now();
  try { localStorage.setItem(SAVE_KEY, JSON.stringify(save)); } catch { /* private mode */ }
  syncSoon();
};
const starsOf = n => save.stars[n] || 0;
const unlocked = () => true;                           // every level is open from the start
const totalStars = () => Object.values(save.stars).reduce((a, b) => a + b, 0);
const nextLevel = () => { for (const L of LEVELS) if (!starsOf(L.n)) return L.n; return LEVELS.length; };

// the puzzle of the day: the same hard level and the same board for everyone on that date
const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const dayNum = () => { const [y, m, d] = today().split('-').map(Number); return Math.round(Date.UTC(y, m - 1, d) / 864e5); };
const dateOf = n => new Date(n * 864e5).toISOString().slice(0, 10);
const dailyLevel = () => LEVELS[40 + (dayNum() * 37) % 60];
const streakAlive = () => save.streak.count >= 2 && (save.streak.last === today() || save.streak.last === dateOf(dayNum() - 1));

// ---------- look: light / dark and the chapter themes ----------
const darkQ = matchMedia('(prefers-color-scheme: dark)');
// the browser bar takes the page colour; a probe element resolves --bg (it may be a color-mix) to a plain colour
const probe = Object.assign(document.createElement('i'), { hidden: true });
probe.style.cssText = 'background: var(--bg); transition: none';
document.body.append(probe);
function paintMeta() { document.querySelector('meta[name=theme-color]')?.setAttribute('content', getComputedStyle(probe).backgroundColor); }
function applyLook() {
  const dark = save.theme === 'dark' || (save.theme === 'auto' && darkQ.matches);
  if (dark) document.documentElement.dataset.dark = ''; else delete document.documentElement.dataset.dark;
  if (save.look === 'bright') document.documentElement.dataset.look = 'bright'; else delete document.documentElement.dataset.look;
  paintMeta();
}
darkQ.addEventListener?.('change', applyLook);
const setTheme = ci => {                               // each chapter has its own look on the game screen
  const h = document.documentElement;
  if (ci === null) delete h.dataset.theme; else h.dataset.theme = ci;
  paintMeta();
};

// ---------- language ----------
function applyLang() {
  setLang(save.lang || autoLang());
  const h = document.documentElement;
  h.lang = getLang();
  document.title = t('docTitle');
  document.querySelector('meta[name=description]')?.setAttribute('content', t('docDesc'));
  for (const el of document.querySelectorAll('[data-t]')) el.textContent = t(el.dataset.t);
  for (const el of document.querySelectorAll('[data-t-aria]')) el.setAttribute('aria-label', t(el.dataset.tAria));
  for (const el of document.querySelectorAll('[data-t-title]')) el.title = t(el.dataset.tTitle);
  [...t('name')].forEach((ch, i) => { const s = $('#logo').children[i]; if (s) s.textContent = ch; });
  $('#hand-label').textContent = t('tutLabel');
}

// ---------- sound (synthesised, no files) ----------
let ac = null;
const audio = () => { try { ac ||= new (window.AudioContext || window.webkitAudioContext)(); if (ac.state === 'suspended' && !document.hidden) ac.resume(); return ac; } catch { return null; } };
function tone(freq, dur = .09, type = 'triangle', vol = .14, when = 0) {
  if (!save.sound || !audio()) return;
  try {
    const t0 = ac.currentTime + when, o = ac.createOscillator(), g = ac.createGain();
    o.type = type; o.frequency.value = freq;
    g.gain.setValueAtTime(vol, t0); g.gain.exponentialRampToValueAtTime(.001, t0 + dur);
    o.connect(g).connect(ac.destination); o.start(t0); o.stop(t0 + dur + .02);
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
  ach: () => [0, 7, 12].forEach((s, i) => tone(988 * Math.pow(2, s / 12), .14, 'sine', .08, i * .07)),
  undo: () => { tone(660, .07, 'triangle', .1); tone(440, .1, 'triangle', .1, .06); },
};
// vibration patterns; navigator.vibrate is missing on iPhone, and browsers refuse it before the first tap
const BUZZ = { ok: 15, boom: [30, 30, 40], win: [40, 60, 40, 60, 80], lose: 300, bad: 8, pick: 6, hammer: 25 };
const vibrate = kind => { try { if (save.vibrate && navigator.userActivation?.hasBeenActive) navigator.vibrate?.(BUZZ[kind]); } catch { /* not supported */ } };

// ---------- music: a soft pentatonic arpeggio over a pad, scheduled a little ahead ----------
const BEAT = 60 / 70, STEP = BEAT / 2;                // eighth notes at 70 bpm
const PROG = [[0, 4, 7], [-3, 0, 4], [-5, 2, 7], [-8, -5, 2]];   // C, Am, G(sus), Em(sus): pentatonic notes only
const ARP = [0, 1, 2, 3, 2, 1, 2, 1];                  // index into the chord tones + the octave
const music = { timer: 0, at: 0, step: 0, out: null };
const hz = s => 261.63 * Math.pow(2, s / 12);
function voice(f, at, dur, type, vol, attack) {
  const o = ac.createOscillator(), g = ac.createGain();
  o.type = type; o.frequency.value = f;
  g.gain.setValueAtTime(0, at); g.gain.linearRampToValueAtTime(vol, at + attack); g.gain.exponentialRampToValueAtTime(.0005, at + dur);
  o.connect(g).connect(music.out); o.start(at); o.stop(at + dur + .05);
}
function musicTick() {
  if (!music.out) return;
  while (music.at < ac.currentTime + .6) {
    const bar = Math.floor(music.step / 8) % PROG.length, i = music.step % 8, ch = PROG[bar];
    if (i === 0) for (const s of ch) voice(hz(s - 12), music.at, BEAT * 4.4, 'sine', .016, 1.4);
    const tones = [...ch, ch[0] + 12];
    voice(hz(tones[ARP[i]] + 12), music.at, STEP * 2.2, 'triangle', .04, .02);
    music.at += STEP; music.step++;
  }
}
function musicStart() {
  if (!save.music || music.timer || document.hidden || !navigator.userActivation?.hasBeenActive || !audio()) return;
  music.out = ac.createGain(); music.out.gain.value = 1; music.out.connect(ac.destination);
  music.at = ac.currentTime + .1; music.step = 0;
  music.timer = setInterval(musicTick, 200); musicTick();
}
function musicStop() {
  clearInterval(music.timer); music.timer = 0;
  const g = music.out; music.out = null;
  if (g) { try { g.gain.setTargetAtTime(0, ac.currentTime, .15); } catch { /* closed */ } setTimeout(() => g.disconnect(), 1200); }
}
document.addEventListener('pointerdown', musicStart);
document.addEventListener('keydown', musicStart);
document.addEventListener('visibilitychange', () => {
  if (document.hidden) { musicStop(); ac?.suspend?.(); } else { ac?.resume?.(); musicStart(); }
});

// ---------- screens ----------
let screen = 'menu';
function show(id) {
  screen = id;
  for (const s of document.querySelectorAll('.screen')) s.hidden = s.id !== id;
  window.scrollTo(0, 0);
}
function openCard(html, onReady) {
  $('#card').innerHTML = html;
  $('#overlay').hidden = false;
  for (const b of $('#card').querySelectorAll('[data-close]')) b.onclick = closeCard;
  for (const b of $('#card').querySelectorAll('[data-share]')) b.onclick = () => share(b.dataset.share);
  for (const b of $('#card').querySelectorAll('[data-post]')) b.onclick = () => postScore(b.dataset.post, +b.dataset.score);
  onReady?.($('#card'));
  ($('#card').querySelector('[data-go]') || $('#card').querySelector('button'))?.focus({ preventScroll: true });
  $('#card').scrollTop = 0;
}
const closeCard = () => { $('#overlay').hidden = true; };

function menu() {
  $('#menu-stars').textContent = totalStars() ? t('starsOf', totalStars(), MAX_STARS) : '';
  $('#marathon-rec').textContent = save.marathon ? t('rec', save.marathon) : t('marathonMoves');
  $('#endless-rec').textContent = save.endless ? t('rec', save.endless) : t('endlessSub');
  const d = save.daily[today()];
  $('#daily-st').textContent = d ? t('dailySolved', d) : t('dailyLevel', dailyLevel().n);
  $('#daily').classList.toggle('done', !!d);
  $('#daily-streak').hidden = !streakAlive();
  $('#daily-streak').textContent = t('streakDays', save.streak.count);
  const m = missions(), done = todayTasks().filter((k, i) => m.have[i] >= TASKS[k][1]).length;
  $('#tasks-n').textContent = `${done}/3`;
  $('#tasks').classList.toggle('done', done === 3);
  $('#achs-n').textContent = `${Object.keys(save.ach).length}/${ACH.length}`;
  $('#coins-n').textContent = t('coins', save.coins);
  $('#league-n').textContent = save.week === cloud.weekStart() && save.weekPts ? t('ptsN', save.weekPts) : t('leagueSub');
  $('#ch-row').innerHTML = CHAPTERS.map((_, i) => chi(i)).join('');
  setChapterColor(0); setTheme(null);
  $('#play').textContent = totalStars() ? t('cont') : t('play');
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
    sec.innerHTML = `<header>${chi(ci)}<h3><small>${t('chapterN', ci + 1)}</small>${chName(ci)}</h3><span class="got">★ ${got}/30</span></header>
      <div class="progress"><i style="width:${done * 10}%"></i></div>
      <p>${chAbout(ci)}</p><button class="how" data-how>${t('howChapter')}</button><div class="levels"></div>`;
    sec.querySelector('[data-how]').onclick = () => rulesCard(ci);
    const grid = sec.querySelector('.levels');
    for (const L of lv) {
      const b = document.createElement('button'), s = starsOf(L.n), open = unlocked(L.n);
      b.className = 'lv' + (!open ? ' lock' : L.n === next && !s ? ' next' : s === 3 ? ' done3' : '');
      b.innerHTML = open ? `${L.n}<span class="st">${'<i>★</i>'.repeat(s)}${'★'.repeat(3 - s)}</span>` : '🔒';
      b.setAttribute('aria-label', open ? t('levelAria', L.n, s) : t('levelLocked', L.n));
      b.onclick = () => {
        if (!open) { b.classList.remove('shake'); void b.offsetWidth; b.classList.add('shake'); sfx.bad(); toast(t('firstPass', nextLevel())); return; }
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
let paid = false, paidLeague = false;                                    // coins for marathon and endless are given once a game
let game = null, level = null, hints = HINTS, hammers = HAMMERS, shuffles = SHUFFLES, undos = UNDOS, busy = false, hammerMode = false;
let mode = 'level';                                    // 'level', 'daily', 'marathon', 'endless' or 'custom' (from the constructor)
let seed = 0, snap = null, used = null, recAtStart = 0, recToasted = false, challenge = null;
const els = new Map();                                 // tile id → element
let cellsEls = [], portalCls = [];
const noGoals = () => mode === 'marathon' || mode === 'endless';

function sizeBoard() {
  const w = Math.min($('#app').clientWidth - 28 - 16, 480);
  const h = window.innerHeight - 330;                  // room for the bars above and the tools below
  const cell = Math.max(38, Math.floor(Math.min(w, Math.max(h, 300)) / N));
  document.documentElement.style.setProperty('--cell', cell + 'px');
  return cell;
}
let CELL = sizeBoard();
window.addEventListener('resize', () => { CELL = sizeBoard(); if (game) { drawPath(); if (tut?.anim) handShow(); } });

function start(n, s) {
  mode = 'level';
  if (challenge && (challenge.n !== n || challenge.seed !== s)) challenge = null;
  begin(LEVELS[n - 1], s);
}
function startDaily() { mode = 'daily'; challenge = null; begin(dailyLevel(), dayNum()); }
const special = extra => ({ n: 0, chapter: 0, k: 0, rule: 'sum', target: 12, goals: {}, ice: null, stones: null, locks: null, timer: 0, marathon: true, ...extra });
function startMarathon() { mode = 'marathon'; challenge = null; begin(special({ moves: 30 })); }
function startEndless() { mode = 'endless'; challenge = null; begin(special({ moves: 999, endless: true })); }
const again = () => mode === 'marathon' ? startMarathon() : mode === 'endless' ? startEndless() : mode === 'daily' ? startDaily() : mode === 'custom' ? playCustom(customCode) : start(level.n, challenge?.seed);

function setRule() {
  $('#rule-op').textContent = OP[level.rule];
  $('#rule-num').textContent = level.target;
  $('#rule-name').textContent = ruleTitle(level);
  $('#rule-desc').textContent = t('ruleDesc.' + level.rule, level.target);
  $('#rule').title = ruleText(level.rule, level.target);
}
function setTitle() {
  const title = $('#lvl-title');
  title.textContent = mode === 'marathon' ? t('marathon') : mode === 'endless' ? t('endless') : mode === 'daily' ? t('dailyN', level.n) : mode === 'custom' ? t('customLvl') : t('levelN', level.n);
  title.classList.toggle('long', title.textContent.length > 11);
  $('#lvl-ch').textContent = mode === 'marathon' ? t('recordC', save.marathon) : mode === 'endless' ? t('recordC', recAtStart)
    : mode === 'custom' ? t('customKicker') : `${t('chapterN', level.chapter + 1)} · ${chName(level.chapter)}`;
}

function begin(L, s) {
  handHide(); tut = null;
  level = L;
  seed = s ?? ((Math.random() * 1e9) | 0);
  game = new Game(level, seed);
  hints = HINTS; hammers = HAMMERS; shuffles = SHUFFLES; undos = UNDOS; snap = null; busy = false; sel = []; setHammer(false);
  used = { hint: 0, undo: 0, boost: 0 };
  paid = false; paidLeague = false;
  if (!noGoals()) { save.stats.played = (save.stats.played || 0) + 1; store(); }
  recAtStart = save.endless; recToasted = false;
  window.summa.game = game;
  setTitle();
  setRule();
  setChapterColor(level.chapter); setTheme(level.chapter);
  lastGoals = '';
  $('#tiles').innerHTML = ''; els.clear();
  $('#cells').innerHTML = '';
  cellsEls = [];
  for (let i = 0; i < N * N; i++) { const d = document.createElement('div'); d.className = 'cell'; $('#cells').append(d); cellsEls.push(d); }
  portalCls = [];                                      // the two cells of a portal share a colour
  (level.portals || []).forEach(([a, b, c, d], i) => { portalCls[a * N + b] = portalCls[c * N + d] = ` portal p${i}`; });
  show('game');
  CELL = sizeBoard();
  render({ fresh: true });
  updateHud();
  drawPath();
  // the first visit to a chapter opens with a card explaining its rules
  const intro = !noGoals() && mode !== 'custom' && !save.seen[level.chapter];
  openCard(mode === 'marathon' ? marathonIntro() : mode === 'endless' ? endlessIntro() : introHtml(intro), card => {
    card.querySelector('[data-go]').onclick = () => {
      closeCard();
      if (!noGoals()) { save.seen[level.chapter] = true; store(); }
      tutorialStart();
    };
  });
}

function introHtml(chapterIntro) {
  const goals = game.goals().map(g => `<li>${goalIcon(g)}${goalText(g, true)}</li>`).join('');
  const how = level.chapter === 0 && chapterIntro ? `<p>${t('how1')}</p><p>${t('how2')}</p>` : '';
  const kicker = mode === 'daily' ? t('kickerDaily', today().split('-').reverse().join('.'))
    : mode === 'custom' ? t('customKicker') : chapterIntro ? t('kickerNewCh', level.chapter + 1) : t('kickerLevel', level.chapter + 1, level.k + 1);
  return `${chi(level.chapter)}<p class="kicker">${kicker}</p>
    <h2>${chapterIntro ? chName(level.chapter) : mode === 'custom' ? t('customLvl') : t('levelN', level.n)}</h2>
    ${chapterIntro ? demoHtml(level.chapter) : ''}${how}
    ${mode === 'daily' ? `<p>${t('dailyNote')}</p>` : ''}
    <div class="rule-box"><div class="target"><i>${OP[level.rule]}</i><b>${level.target}</b></div><span>${ruleText(level.rule, level.target)}</span></div>
    <ul>${goals}</ul>
    <p>${t('movesPerLevel', level.moves)}</p>
    <div class="actions"><button class="btn" data-go>${t('startBtn')}</button></div>`;
}

function marathonIntro() {
  return `<span class="chi c0">∞</span><p class="kicker">${t('special')}</p><h2>${t('marathon')}</h2>
    <p>${t('marathonText1')}</p>
    <p>${t('marathonText2')}</p>
    <div class="stats"><div><small>${t('movesStat')}</small><b>30</b></div><div><small>${t('recordStat')}</small><b>${save.marathon}</b></div></div>
    <div class="actions"><button class="btn" data-go>${t('startBtn')}</button></div>`;
}
function endlessIntro() {
  return `<span class="chi c0 zen">🧘</span><p class="kicker">${t('special')}</p><h2>${t('endless')}</h2>
    <p>${t('endlessText')}</p>
    <div class="stats"><div><small>${t('recordStat')}</small><b>${save.endless}</b></div><div><small>${t('chainsStat')}</small><b>${save.endlessChains}</b></div></div>
    <div class="actions"><button class="btn" data-go>${t('startBtn')}</button>
    ${save.endless ? `<button class="btn ghost slim" data-share="endless">📣 ${t('share')}</button>` : ''}</div>`;
}
function rulesCard(ci = level ? level.chapter : 0) {
  const L = LEVELS.find(x => x.chapter === ci);
  openCard(`${chi(ci)}<p class="kicker">${t('rulesKicker', ci + 1)}</p><h2>${chName(ci)}</h2>${demoHtml(ci)}
    <ul class="tips">
      <li><span class="gi tip-i">⇄</span>${t('tip8')}</li>
      <li><span class="gi tip-i">💥</span>${t('tipBomb', L.rule === 'prod' ? 4 : 5)}</li>
      <li><span class="gi tip-i">🔨</span>${t('tipBoost')}</li>
      <li><span class="gi tip-i">↶</span>${t('tipUndo')}</li>
    </ul>
    <div class="actions"><button class="btn" data-go data-close>${t('gotIt')}</button></div>`);
}

function goalText(g, long = false) {
  if (long) return t('goalLong.' + g.kind, g);
  return g.left !== undefined ? `${g.left}` : g.kind === 'gems' ? `${g.have}/${g.need}` : `${Math.min(g.have, g.need)}/${g.need}`;
}
const goalIcon = g => g.kind === 'score' ? '<span class="gi score">★</span>'
  : g.kind === 'digit' ? `<span class="gi digit">${g.v}</span>`
  : g.kind === 'ice' ? '<span class="gi ice"></span>'
  : g.kind === 'stones' ? '<span class="gi stone"></span>'
  : g.kind === 'locks' ? '<span class="gi lock"></span>'
  : g.kind === 'timers' ? '<span class="gi timer">⏱</span>'
  : g.kind === 'chains' ? '<span class="gi digit">🔗</span>'
  : '<span class="gi gem"></span>';

let lastGoals = '';
function updateHud() {
  const inf = mode === 'endless';
  $('#moves').textContent = inf ? '∞' : game.moves;
  $('#moves-unit').textContent = inf ? t('stage', game.stage()) : t('movesUnit', game.moves);
  $('#moves-box').classList.toggle('inf', inf);
  $('#moves-bar').style.strokeDashoffset = inf ? 0 : (125.7 * (1 - game.moves / level.moves)).toFixed(1);
  $('#moves-box').classList.toggle('low', !inf && game.moves <= 3 && !game.won());
  const sc = $('#score');
  if (sc.textContent !== String(game.score)) { sc.textContent = game.score; sc.classList.remove('up'); void sc.offsetWidth; sc.classList.add('up'); }
  $('#hint-n').textContent = hints + save.bonusHints;
  $('#hint').disabled = !(hints + save.bonusHints);
  $('#hammer-n').textContent = hammers + save.bonusHammers;
  $('#hammer').disabled = !(hammers + save.bonusHammers) && !hammerMode;
  $('#shuffle-n').textContent = shuffles;
  $('#shuffle').disabled = !shuffles;
  $('#undo').hidden = noGoals();
  $('#undo-n').textContent = undos;
  $('#undo').disabled = !undos || !snap || game.won() || game.lost();
  const list = game.goals();
  if (mode === 'marathon') list.push({ kind: 'score', have: game.score, need: Math.max(save.marathon, 1), done: false, rec: save.marathon });
  if (inf) list.push({ kind: 'score', done: false, rec: recAtStart }, { kind: 'chains', have: game.chains || 0, done: false });
  const sig = getLang() + JSON.stringify(list);
  if (sig === lastGoals) return;
  const old = lastGoals ? JSON.parse(lastGoals.slice(2)) : [];
  lastGoals = sig;
  $('#goals').innerHTML = list.map((g, i) => {
    const changed = old[i] && JSON.stringify(old[i]) !== JSON.stringify(g);
    if (g.rec !== undefined) return `<li class="goal" title="${t('recTitle')}">${goalIcon(g)}<span>${t('recPill', g.rec)}</span></li>`;
    if (g.kind === 'chains') return `<li class="goal">${goalIcon(g)}<span>${t('chainsPill', g.have)}</span></li>`;
    return `<li class="goal${g.done ? ' done' : ''}" title="${goalText(g, true)}">${goalIcon(g).replace('class="gi', `class="gi${changed ? ' bump' : ''}`)}<span>${goalText(g)}</span></li>`;
  }).join('');
}

// draws every tile at its place; new tiles fall from above their column
function render({ fresh = false, gone = new Set() } = {}) {
  const seen = new Set();
  for (let c = 0; c < N; c++) {
    let stretchTop = 0;                                // tallest drop among new tiles of the current stretch
    for (let r = N - 1; r >= 0; r--) {
      const tl = game.board[r][c];
      if (!tl) continue;
      if (tl.t === 'stone') { stretchTop = 0; }
      seen.add(tl.id);
      let el = els.get(tl.id);
      const isNew = !el;
      if (isNew) {
        el = document.createElement('div');
        el.innerHTML = '<div class="face"></div>';
        els.set(tl.id, el);
        $('#tiles').append(el);
      }
      el.className = 'tile ' + tl.t + (tl.bomb ? ' bomb' : '') + (tl.lock ? ' lock' : '') + (tl.timer ? ` timer${tl.timer <= 2 ? ' urgent' : ''}` : '')
        + (tl.t === 'stone' ? ` hp${tl.hp}${tl.hp < (el.dataset.hp0 || tl.hp) ? ' cracked' : ''}` : '');
      if (tl.t === 'stone' && !el.dataset.hp0) el.dataset.hp0 = tl.hp;
      const face = el.firstChild;
      if (tl.t === 'num') {
        el.dataset.v = tl.v;
        face.innerHTML = tl.v + (tl.x2 ? '<span class="x2">×2</span>' : '') + (tl.timer ? `<span class="tm">${tl.timer}</span>` : '') + (tl.lock ? '<span class="lk"></span>' : '');
      } else face.textContent = '';
      el.style.setProperty('--c', c);
      if (isNew && tl.from && !fresh) {
        if (!stretchTop) {                             // the highest new tile in this stretch has the largest `from`
          let rr = r, top = tl.from;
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
      delete tl.from;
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
    d.className = 'cell' + (ice ? ` ice${ice}` : '') + (portalCls[r * N + c] || '');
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

function pick(p) {
  const tile = game.board[p.r][p.c];
  if (!tile || tile.t !== 'num') return;
  if (tile.lock) { if (!pick.warned) { toast(t('lockedTile')); pick.warned = true; } return; }
  const i = sel.findIndex(q => q.r === p.r && q.c === p.c);
  if (i >= 0 && i === sel.length - 2) { elAt(sel.pop())?.classList.remove('sel', 'good'); sfx.pick(sel.length); return markSel(); }
  if (i >= 0) return;
  if (sel.length && !game.linked(sel[sel.length - 1], p)) return;
  sel.push(p);
  sfx.pick(sel.length);
  vibrate('pick');
  markSel();
}
function markSel() {
  const vals = sel.map(p => game.board[p.r][p.c].v);
  const ok = game.ruleOk(vals);
  for (const p of sel) { const el = elAt(p); el?.classList.add('sel'); el?.classList.toggle('good', ok); }
  const run = $('#running');
  if (!sel.length) { run.textContent = ''; run.className = 'running'; }
  else {
    const v = game.running(sel), tg = level.target, rule = level.rule;
    if (rule === 'mult') run.innerHTML = `${v}<small>${v % tg ? t('rem', v % tg) : t('divides')}</small>`;
    else if (rule === 'ladder') run.innerHTML = `${v}<small>${t('ofPlus', tg)}</small>`;
    else run.textContent = Number.isNaN(v) ? '—' : v;
    const broken = rule === 'ladder' && !ladderSoFar(vals);
    const over = rule === 'sum' || rule === 'mirror' ? v > tg : rule === 'prod' ? v > tg || tg % v : rule === 'div' ? Number.isNaN(v) || v < tg : broken;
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
  if (tut) { handHide(); clearTimeout(tut.idle); }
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
const handIdle = () => { if (tut) { clearTimeout(tut.idle); tut.idle = setTimeout(handShow, 4000); } };
const finish = () => {
  handIdle();
  if (!drawing) return;
  drawing = false;
  if (sel.length < 2) return clearSel();
  submit(sel.slice());
};
board.addEventListener('pointerup', finish);
board.addEventListener('pointercancel', () => { drawing = false; clearSel(); handIdle(); });

const iceSum = () => game.ice.flat().reduce((a, b) => a + b, 0);
function submit(path) {
  if (!game.valid(path)) {
    sfx.bad(); vibrate('bad');
    board.classList.remove('shake'); void board.offsetWidth; board.classList.add('shake');
    const rule = level.rule, min = minLen(level), v = game.running(path), tg = level.target;
    if (path.length < min) toast(t('needMin', min));
    else if (rule === 'ladder') toast(t('badLadder'));
    else if (rule === 'sum') toast(t('badSum', v, tg));
    else if (rule === 'prod') toast(t('badProd', v, tg));
    else if (rule === 'alt') toast(t('badAlt', v, tg));
    else if (rule === 'div') toast(Number.isNaN(v) ? t('badDivRem') : t('badDiv', v, tg));
    else if (rule === 'mirror') toast(isMirror(path.map(p => game.board[p.r][p.c].v)) ? t('badSum', v, tg) : t('badMirror'));
    else toast(t('badMult', v, tg));
    return clearSel();
  }
  const before = noGoals() ? null : game.snapshot();     // for the undo button
  const gemsBefore = game.gems, ice0 = iceSum(), stage0 = game.stage();
  const gemIds = new Set(game.board.flat().filter(x => x?.t === 'gem').map(x => x.id));
  const stonesHp = new Map(game.board.flat().filter(x => x?.t === 'stone').map(x => [x.id, x.hp]));
  const last = path[path.length - 1];
  const colors = path.map(p => getComputedStyle(elAt(p).firstChild).backgroundColor);
  const ev = game.play(path);
  if (!ev) return clearSel();
  snap = before;
  path.forEach((p, i) => shards(p, colors[i], 6));
  busy = true;
  clearSel();
  if (tut) { save.tutorial = true; handHide(); tut = null; }
  counted(ev, path, ice0 - iceSum(), game.gems - gemsBefore);
  // effects
  sfx.ok(ev.n);
  float(`+${ev.gained}${ev.x2 ? ' ×2' : ''}`, last);
  for (const b of ev.blasts) blast(b);
  if (ev.blasts.length) {
    sfx.boom(); vibrate('boom');
    board.classList.remove('quake'); void board.offsetWidth; board.classList.add('quake');
    for (const b of ev.blasts) for (let dr = -1; dr <= 1; dr++) for (let dc = -1; dc <= 1; dc++) shards({ r: b.r + dr, c: b.c + dc }, '#ffc21a', 3);
  } else vibrate('ok');
  if (ev.n >= 4 || ev.blasts.length) combo(ev.blasts.length > 1 ? t('chainReaction') : ev.blasts.length ? t('boom') : t('combo')[Math.min(ev.n, 7)]);
  render({ gone: gemIds });
  for (const [id, hp] of stonesHp) {
    const el = els.get(id), st = game.board.flat().find(x => x?.id === id);
    if (el && st && st.hp < hp) el.classList.add('hit');
  }
  if (game.gems > gemsBefore) { sfx.gem(); toast(t('gemsDown', game.gems - gemsBefore)); }
  else if (ev.bomb) toast(t('bombReady'));
  else if (ev.shuffled) toast(t('reshuffled'));
  for (const p of ev.rescued || []) { const el = elAt(p); if (el) { el.classList.remove('flip'); void el.offsetWidth; el.classList.add('flip'); } }
  if (ev.unlocked.length) {
    sfx.unlock();
    for (const p of ev.unlocked) { const el = elAt(p); if (el) el.classList.add('opened'); shards(p, '#5b6478', 4); }
    if (!game.won()) toast(t('locksOpened', ev.unlocked.length));
  }
  if (ev.defused && !game.won()) toast(t('defusedT', ev.defused));
  if (game.board.flat().some(x => x?.timer && x.timer <= 2) && !ev.boom) sfx.tick();
  if (ev.target) { setRule(); const tg = $('#rule-target'); tg.classList.remove('bump'); void tg.offsetWidth; tg.classList.add('bump'); }
  if (mode === 'endless') {
    if (game.stage() > stage0) toast(t('stageUp', game.stage()));
    endlessSave();
  }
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
// lifetime counters, today's tasks and achievements after one chain
function counted(ev, path, iceGone, gemsGot) {
  const st = save.stats;
  st.chains++; st.bombs += ev.blasts.length; st.defused += ev.defused; st.ice += iceGone;
  st.locks += ev.unlocked.length; st.gems += gemsGot; st.longest = Math.max(st.longest, path.length);
  progress('chain6', path.length >= 6 ? 1 : 0);
  progress('bombs', ev.blasts.length);
  progress('ice', iceGone);
  progress('x2', ev.x2 ? 1 : 0);
  progress('score', ev.gained);
  if (ev.blasts.length >= 2) unlock('combo');
  if (ev.x2) unlock('x2');
  checkAch();
  store();
}
// endless mode: the best score and the most chains are saved after every move
function endlessSave() {
  save.endlessChains = Math.max(save.endlessChains, game.chains || 0);
  if (game.score > save.endless) {
    save.endless = game.score;
    if (recAtStart > 0 && !recToasted) { recToasted = true; toast(t('newRecord'), true); sfx.win(); }
  }
  checkAch(); store();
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
  const tl = game.board[r]?.[c];
  if (!tl || tl.t === 'gem') return toast(t('hammerWhat'));
  const color = getComputedStyle(els.get(tl.id).firstChild).backgroundColor;
  const ice0 = iceSum();
  const ev = game.hammer(r, c);
  if (!ev) return;
  if (hammers) hammers--; else { save.bonusHammers--; store(); }   // the level's own hammer goes first, then bought ones
  setHammer(false); snap = null; used.boost++;
  const gone = ice0 - iceSum();
  if (gone) { save.stats.ice += gone; progress('ice', gone); checkAch(); store(); }
  sfx.hammer(); vibrate('hammer');
  shards({ r, c }, color, 10); blast({ r, c });
  board.classList.remove('quake'); void board.offsetWidth; board.classList.add('quake');
  render();
  if (ev.shuffled) toast(t('reshuffled'));
  updateHud();
  if (game.won()) { busy = true; setTimeout(() => { busy = false; win(); }, 420); }
}
$('#hammer').onclick = () => {
  if (busy || !game || game.won() || game.lost()) return;
  if (hammerMode) return setHammer(false);
  if (!(hammers + save.bonusHammers)) return;
  clearHint(); clearSel(); setHammer(true);
  toast(t('hammerTap'));
};
$('#shuffle').onclick = () => {
  if (busy || !shuffles || !game || game.won() || game.lost()) return;
  clearHint(); clearSel(); setHammer(false);
  game.shuffle(); shuffles--; snap = null; used.boost++;
  sfx.ok(4);
  render();
  for (const el of els.values()) { el.classList.remove('flip'); void el.offsetWidth; el.classList.add('flip'); }
  updateHud();
  if (tut) handShow();
};
// undo: put back the board as it was before the last chain and draw it again
function undo() {
  if (busy || !snap || !undos || !game || game.won() || game.lost()) return;
  game.restore(snap); snap = null; undos--; used.undo++;
  clearHint(); clearSel(); setHammer(false);
  $('#tiles').innerHTML = ''; els.clear();
  render({ fresh: true });
  setRule(); updateHud();
  sfx.undo(); toast(t('undone'));
}
$('#undo').onclick = undo;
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
// ordinary toasts replace each other; important ones (rewards, achievements) wait in a queue and are not cut short
const toastQ = [];
let toastTimer = 0, toastImportant = false;
function toast(text, important = false) {
  if (important) { toastQ.push(text); if (!toastImportant) nextToast(); return; }
  if (toastImportant) return;
  showToast(text, 1500);
}
function showToast(text, ms) {
  const el = $('#toast');
  el.textContent = text; el.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { el.classList.remove('show'); toastImportant = false; if (toastQ.length) setTimeout(nextToast, 220); }, ms);
}
function nextToast() { const text = toastQ.shift(); if (text === undefined) return; toastImportant = true; showToast(text, 2200); }

// ---------- hints ----------
let hintTimer = 0;
function clearHint() { clearTimeout(hintTimer); for (const el of els.values()) el.classList.remove('hint'); }
$('#hint').onclick = () => {
  if (!(hints + save.bonusHints) || busy || game.won() || game.lost()) return;
  const p = best(game);
  if (!p) return;
  if (hints) hints--; else { save.bonusHints--; store(); }   // the level's own hints go first, then the earned ones
  used.hint++;
  updateHud(); clearHint();
  if (tut) handHide();
  for (const q of p) elAt(q)?.classList.add('hint');
  hintTimer = setTimeout(clearHint, 2600);
};

// ---------- tutorial: a finger shows the first chain on level 1 ----------
let tut = null;
function tutorialStart() {
  if (mode !== 'level' || level.n !== 1 || save.tutorial) return;
  tut = { idle: 0, anim: null };
  handShow();
}
function handShow() {
  if (!tut || !game || game.won()) return;
  if (busy || drawing || !$('#overlay').hidden) { handIdle(); return; }
  // the shortest chain on the board: easiest to follow for a first move
  const p = game.paths(400, 7, 8).sort((a, b) => a.length - b.length)[0];
  if (!p) return;
  const h = $('#hand'), n = p.length;
  const frames = [{ offset: 0, opacity: 0, at: p[0] }, { offset: .1, opacity: 1, at: p[0] }];
  p.forEach((q, i) => frames.push({ offset: .15 + .65 * i / (n - 1), opacity: 1, at: q }));
  frames.push({ offset: .9, opacity: 1, at: p[n - 1] }, { offset: 1, opacity: 0, at: p[n - 1] });
  h.hidden = false; $('#hand-label').hidden = false;
  tut.anim?.cancel();
  tut.anim = h.animate(frames.map(f => ({ offset: f.offset, opacity: f.opacity, transform: `translate(${(f.at.c + .5) * CELL}px, ${(f.at.r + .5) * CELL}px)` })), { duration: 1800, iterations: Infinity });
  for (const el of els.values()) el.classList.remove('tut');
  for (const q of p) elAt(q)?.classList.add('tut');
}
function handHide() {
  if (tut) { tut.anim?.cancel(); tut.anim = null; clearTimeout(tut.idle); }
  $('#hand').hidden = true; $('#hand-label').hidden = true;
  for (const el of els.values()) el.classList.remove('tut');
}

// ---------- daily tasks ----------
const TASKS = [['chain6', 1], ['bombs', 3], ['levels', 2], ['stars3', 1], ['nohint', 1], ['score', 3000], ['ice', 15], ['marathon', 1], ['daily', 1], ['x2', 1]];
function todayTasks() {                                // the same three tasks for everyone on a date
  const R = rng(dayNum() * 31 + 7), pool = TASKS.map((_, i) => i), out = [];
  for (let k = 0; k < 3; k++) out.push(pool.splice(Math.floor(R() * pool.length), 1)[0]);
  return out;
}
function missions() {
  if (save.missions.day !== today()) { save.missions = { day: today(), have: [0, 0, 0], claimed: false }; store(); }
  return save.missions;
}
function progress(id, amount = 1) {
  if (!amount) return;
  const m = missions(), list = todayTasks(), i = list.findIndex(k => TASKS[k][0] === id);
  if (i < 0) return;
  const need = TASKS[list[i]][1];
  if (m.have[i] >= need) return;
  m.have[i] = Math.min(need, m.have[i] + amount);
  if (!m.claimed && list.every((k, j) => m.have[j] >= TASKS[k][1])) {
    m.claimed = true; save.bonusHints += 1;
    toast(t('tasksAll'), true);
    earn(20);
    unlock('tasks');
    if (game && screen === 'game') updateHud();
  }
  store();
}
function tasksCard() {
  const m = missions(), list = todayTasks();
  const items = list.map((k, i) => {
    const [id, need] = TASKS[k], have = m.have[i], done = have >= need;
    return `<li class="task${done ? ' done' : ''}"><span class="gi tip-i">${done ? '✓' : i + 1}</span>
      <div><b>${t('tasks.' + id)}</b><div class="tbar"><i style="width:${Math.round(100 * have / need)}%"></i></div></div><small>${have}/${need}</small></li>`;
  }).join('');
  openCard(`<span class="chi c5">✅</span><p class="kicker">${today().split('-').reverse().join('.')}</p><h2>${t('tasksBtn')}</h2>
    <ul class="tasks">${items}</ul>
    <p class="tip">${m.claimed ? t('tasksClaimed') : t('tasksReward')}</p>
    <div class="actions"><button class="btn" data-close data-go>${t('gotIt')}</button></div>`);
}

// ---------- achievements ----------
const ACH = [
  ['first_win', '🎉'], ['stars3', '⭐'], ['ch1', '🎓'], ['ch5', '📚'], ['all', '👑'], ['chstars', '💯'], ['stars150', '🌟'], ['stars330', '🏆'],
  ['chain7', '🔗'], ['chain10', '🐍'], ['bomb1', '💥'], ['bombs50', '🧨'], ['combo', '⚡'], ['x2', '✖️'], ['defuse10', '⏱️'], ['ice100', '🧊'],
  ['locks50', '🔓'], ['gems20', '💎'], ['daily1', '📅'], ['streak7', '🔥'], ['streak30', '🗓️'], ['marathon', '🏃'], ['endless50', '🧘'],
  ['nohelp', '💪'], ['tasks', '✅'], ['share', '📣'],
];
function unlock(id, quiet = false) {
  if (save.ach[id]) return;
  save.ach[id] = today(); earn(10);
  if (!quiet) { toast(t('achToast', t('ach.' + id)[0]), true); sfx.ach(); }
}
function checkAch(quiet = false) {
  const st = save.stats, tot = totalStars();
  const allStars = (a, b) => LEVELS.slice(a - 1, b).every(L => starsOf(L.n) > 0);
  const cond = {
    first_win: st.levelsWon > 0 || tot > 0,
    stars3: Object.values(save.stars).some(s => s >= 3),
    ch1: allStars(1, 10), ch5: allStars(1, 50), all: allStars(1, LEVELS.length),
    chstars: CHAPTERS.some((_, ci) => LEVELS.filter(L => L.chapter === ci).every(L => starsOf(L.n) === 3)),
    stars150: tot >= 150, stars330: tot >= MAX_STARS,
    chain7: st.longest >= 7, chain10: st.longest >= 10, bomb1: st.bombs >= 1, bombs50: st.bombs >= 50,
    defuse10: st.defused >= 10, ice100: st.ice >= 100, locks50: st.locks >= 50, gems20: st.gems >= 20,
    daily1: Object.keys(save.daily).length > 0, streak7: save.streak.best >= 7, streak30: save.streak.best >= 30,
    marathon: save.marathon >= 10000, endless50: save.endlessChains >= 50,
  };
  for (const [id, ok] of Object.entries(cond)) if (ok) unlock(id, quiet);
}
function achCard() {
  const got = ACH.filter(([id]) => save.ach[id]).length;
  const items = ACH.map(([id, e]) => {
    const [title, desc] = t('ach.' + id), on = !!save.ach[id];
    return `<div class="ach${on ? ' on' : ''}"><span class="ae">${e}</span><b>${title}</b><small>${desc}</small></div>`;
  }).join('');
  openCard(`<p class="kicker">${t('ofTotal', got, ACH.length)}</p><h2>${t('achBtn')}</h2>
    <div class="ach-grid">${items}</div>
    <div class="actions"><button class="btn" data-close data-go>${t('gotIt')}</button></div>`);
}

// ---------- coins, the shop and statistics ----------
function earn(n) {
  save.coins += n;
  save.stats.coinsEarned = (save.stats.coinsEarned || 0) + n;
  store();
}
// tile colours sold in the shop: [face, shadow, text] for the digits 1…9
const SKINS = {
  classic: { price: 0, c: [null, ['#3db33d', '#2a8a2a'], ['#1e9be8', '#1577b5'], ['#a560e8', '#7f42bf'], ['#ff8a1f', '#d16a08'], ['#f2453d', '#c02c25'], ['#ffc21a', '#d49c00', '#5a3f00'], ['#2d5bd8', '#1e42a8'], ['#14b8a6', '#0c8a7c'], ['#e8559e', '#bc3a7b']] },
  pastel: { price: 150, c: [null, ['#7fd8a4', '#4fb07c', '#1d5135'], ['#7cc4f4', '#4a9ad0', '#173f5c'], ['#c3a3f3', '#9a78d6', '#3d2566'], ['#ffb877', '#e08f4a', '#5c3410'], ['#ff8f8a', '#d9635e', '#5c1d1a'], ['#ffe27a', '#d9b843', '#5a4600'], ['#8ea6f0', '#5f78cc', '#1c2a5c'], ['#6fdccf', '#3fb3a6', '#124a43'], ['#f7a1c9', '#d474a2', '#5c1c3b']] },
  neon: { price: 250, c: [null, ['#00c853', '#008c3a'], ['#00b0ff', '#0081cc'], ['#d500f9', '#9e00b8'], ['#ff6d00', '#c45400'], ['#ff1744', '#c4002e'], ['#ffd600', '#c7a600', '#4a3d00'], ['#2979ff', '#0050cc'], ['#1de9b6', '#00b386', '#003d2e'], ['#f50057', '#b80041']] },
  night: { price: 200, c: [null, ['#2e6b3f', '#1b4427'], ['#24578a', '#163a5f'], ['#5b3a8c', '#3c2560'], ['#8a5222', '#5e3714'], ['#8a2e2b', '#5e1c1a'], ['#8a7020', '#5e4c12'], ['#2b3f8a', '#1a285e'], ['#1f6e66', '#124741'], ['#8a2f5c', '#5e1d3d']] },
};
const skinStyle = (k, v) => { const [f, d, ink = '#fff'] = SKINS[k].c[v]; return `--f:${f};--d:${d};color:${ink}`; };
function applySkin() {
  if (!SKINS[save.skin]) save.skin = 'classic';
  let el = document.getElementById('skin-css');
  if (!el) { el = document.createElement('style'); el.id = 'skin-css'; document.head.append(el); }
  el.textContent = save.skin === 'classic' ? '' : [1, 2, 3, 4, 5, 6, 7, 8, 9]
    .map(v => `.tile:not(.bomb)[data-v="${v}"] .face, .demo .mt[data-v="${v}"] { ${skinStyle(save.skin, v)} }`).join('\n');
}
applySkin();
const ITEMS = [['hint', '💡', 30], ['hammer', '🔨', 40]];
function shopCard() {
  const have = { hint: save.bonusHints, hammer: save.bonusHammers };
  const items = ITEMS.map(([id, e, price]) => `<li><span class="mi">${e}</span><div><b>${t('item.' + id)[0]}</b><small>${t('item.' + id)[1]} · ${t('have', have[id])}</small></div>
    <button class="btn slim" data-buy="${id}" ${save.coins < price ? 'disabled' : ''}>${t('price', price)}</button></li>`).join('');
  const skins = Object.entries(SKINS).map(([k, sk]) => {
    const own = save.skins.includes(k) || !sk.price, on = save.skin === k;
    const tiles = [1, 2, 3, 4, 5, 6, 7, 8, 9].map(v => `<span class="mt" style="${skinStyle(k, v)}">${v}</span>`).join('');
    const btn = on ? `<button class="btn ghost slim" disabled>${t('chosen')}</button>`
      : own ? `<button class="btn ghost slim" data-skin="${k}">${t('choose')}</button>`
      : `<button class="btn slim" data-skin="${k}" ${save.coins < sk.price ? 'disabled' : ''}>${t('price', sk.price)}</button>`;
    return `<li class="skin${on ? ' on' : ''}"><div><b>${t('skin.' + k)}</b><div class="skin-tiles">${tiles}</div></div>${btn}</li>`;
  }).join('');
  openCard(`<span class="chi c3">🪙</span><p class="kicker">${t('coins', save.coins)}</p><h2>${t('shopBtn')}</h2>
    <p class="tip">${t('shopText')}</p><ul class="shop">${items}</ul>
    <h3 class="shop-h">${t('skinsTitle')}</h3><ul class="shop">${skins}</ul>
    <div class="actions"><button class="btn ghost" data-close>${t('done')}</button></div>`, card => {
    card.querySelectorAll('[data-buy]').forEach(b => b.onclick = () => {
      const [id, , price] = ITEMS.find(x => x[0] === b.dataset.buy);
      if (save.coins < price) return toast(t('notEnough'));
      save.coins -= price;
      if (id === 'hint') save.bonusHints++; else save.bonusHammers++;
      store(); sfx.ok(3); toast(t('bought'));
      if (game && screen === 'game') updateHud();
      shopCard();
    });
    card.querySelectorAll('[data-skin]').forEach(b => b.onclick = () => {
      const k = b.dataset.skin, sk = SKINS[k];
      if (!save.skins.includes(k) && sk.price) {
        if (save.coins < sk.price) return toast(t('notEnough'));
        save.coins -= sk.price; save.skins.push(k); sfx.ok(4); toast(t('bought'));
      }
      save.skin = k; store(); applySkin(); shopCard();
    });
    card.querySelector('[data-close]').onclick = () => { closeCard(); if (screen === 'menu') menu(); };
  });
}
function statsCard() {
  const st = save.stats;
  let fav = -1, favN = 0;
  CHAPTERS.forEach((_, ci) => { if ((st['w' + ci] || 0) > favN) { favN = st['w' + ci]; fav = ci; } });
  const rows = [
    ['played', st.played || 0], ['levelsWon', st.levelsWon], ['stars', `${totalStars()} / ${MAX_STARS}`], ['chains', st.chains], ['longest', st.longest],
    ['bombs', st.bombs], ['defused', st.defused], ['ice', st.ice], ['locks', st.locks], ['gems', st.gems],
    ['streak', save.streak.best], ['marathon', save.marathon], ['endless', save.endless], ['coinsEarned', st.coinsEarned || 0],
  ];
  openCard(`<span class="chi c7">📊</span><h2>${t('statsBtn')}</h2>
    ${fav >= 0 ? `<div class="fav">${chi(fav)}<div><small>${t('st.fav')}</small><b>${chName(fav)}</b><small>${t('favWins', favN)}</small></div></div>` : ''}
    <ul class="statlist">${rows.map(([k, v]) => `<li><span>${t('st.' + k)}</span><b>${typeof v === 'number' ? fmt(v) : v}</b></li>`).join('')}</ul>
    <div class="actions"><button class="btn ghost" data-close>${t('done')}</button></div>`, card => {
    card.querySelector('[data-close]').onclick = closeCard;
  });
}

// ---------- account, cloud copy and the weekly league ----------
const TIERS = ['🥉', '🥈', '🥇'];
function leaguePts(n) {
  if (save.week !== cloud.weekStart()) { save.week = cloud.weekStart(); save.weekPts = 0; }
  save.weekPts += Math.max(0, n);
}
let syncTimer = 0, lastSync = 0, syncing = false;
function syncSoon() {
  if (!cloud.signedIn()) return;
  clearTimeout(syncTimer);
  syncTimer = setTimeout(() => syncNow().catch(() => { /* tried again after the next change */ }), 4000);
}
const leagueName = () => (save.name || cloud.email().split('@')[0] || 'Numo').slice(0, 16).padEnd(2, '.');
async function syncNow(pullFirst = false) {
  if (!cloud.signedIn() || syncing) return;
  syncing = true;
  try {
    if (pullFirst) {
      const remote = await cloud.pull();
      if (remote) {
        Object.assign(save, cloud.mergeSave(save, remote));
        try { localStorage.setItem(SAVE_KEY, JSON.stringify(save)); } catch { /* private mode */ }
        applySkin();
      }
    }
    if (save.week !== cloud.weekStart()) { save.week = cloud.weekStart(); save.weekPts = 0; }
    await cloud.push(save, { name: leagueName(), week: save.week, pts: save.weekPts });
    lastSync = Date.now();
  } finally { syncing = false; }
}
const errText = e => t('cloudErr.' + (e instanceof cloud.CloudError ? e.message : 'fail'));
const noticeCard = (title, text) => openCard(`<h2>${title}</h2><p class="tip">${text}</p><div class="actions"><button class="btn" data-close>${t('gotIt')}</button></div>`, c => { c.querySelector('[data-close]').onclick = closeCard; });
function accountCard(mode = 'in') {
  if (cloud.signedIn()) {
    const when = lastSync ? new Date(lastSync).toLocaleTimeString(getLang() === 'en' ? 'en-GB' : 'ru-RU', { hour: '2-digit', minute: '2-digit' }) : '';
    openCard(`<span class="chi c12">☁️</span><h2>${t('account')}</h2>
      <p class="tip"><b>${esc(cloud.email())}</b></p>
      <p class="tip">${when ? t('syncedAt', when) : t('syncText')}</p>
      <div class="actions"><button class="btn" data-sync>${t('syncNow')}</button>
        <div class="row"><button class="btn ghost" data-out>${t('signOut')}</button><button class="btn ghost" data-close>${t('done')}</button></div></div>`, card => {
      card.querySelector('[data-sync]').onclick = async e => {
        e.target.disabled = true;
        try { await syncNow(true); toast(t('synced')); accountCard(); if (screen === 'menu') menu(); } catch (err) { toast(errText(err)); e.target.disabled = false; }
      };
      card.querySelector('[data-out]').onclick = async () => { await cloud.signOut(); toast(t('signedOut')); accountCard(); };
      card.querySelector('[data-close]').onclick = closeCard;
    });
    return;
  }
  const up = mode === 'up', forgot = mode === 'forgot';
  openCard(`<span class="chi c12">☁️</span><h2>${forgot ? t('forgot') : up ? t('signUp') : t('signIn')}</h2>
    <p class="tip">${forgot ? t('forgotText') : t('accountText')}</p>
    <form class="auth" novalidate>
      ${up ? `<input name="nick" maxlength="16" autocomplete="nickname" placeholder="${t('lbNamePh')}" value="${esc(save.name)}">` : ''}
      <input name="mail" type="email" autocomplete="email" placeholder="${t('emailPh')}">
      ${forgot ? '' : `<input name="pass" type="password" autocomplete="${up ? 'new-password' : 'current-password'}" placeholder="${t('passPh')}">`}
      <p class="auth-err" hidden></p>
      <button class="btn" type="submit">${forgot ? t('sendLink') : up ? t('signUp') : t('signIn')}</button>
    </form>
    <p class="links">${up || forgot ? `<button class="link" data-mode="in">${t('haveAccount')}</button>` : `<button class="link" data-mode="up">${t('noAccount')}</button> · <button class="link" data-mode="forgot">${t('forgot')}</button>`}</p>
    <div class="actions"><button class="btn ghost" data-close>${t('cancel')}</button></div>`, card => {
    const f = card.querySelector('form'), err = card.querySelector('.auth-err');
    const fail = text => { err.textContent = text; err.hidden = false; };
    f.onsubmit = async e => {
      e.preventDefault();
      const mail = f.mail.value.trim(), pass = f.pass?.value || '', name = f.nick?.value.trim() || '';
      if (!/^\S+@\S+\.\S+$/.test(mail)) return fail(t('cloudErr.badEmail'));
      if (!forgot && pass.length < 6) return fail(t('cloudErr.weakPass'));
      if (up && (name.length < 2 || name.length > 16)) return fail(t('lbNameErr'));
      const btn = f.querySelector('button[type=submit]'); btn.disabled = true;
      try {
        if (forgot) { await cloud.recover(mail); return noticeCard(t('checkMail'), t('recoverSent')); }
        if (up) {
          save.name = name; store();
          if (!await cloud.signUp(mail, pass, name)) return noticeCard(t('checkMail'), t('confirmSent', esc(mail)));
        } else await cloud.signIn(mail, pass);
        await syncNow(true);
        toast(t('signedInT'), true);
        closeCard();
        if (screen === 'menu') menu();
      } catch (er) { fail(errText(er)); btn.disabled = false; }
    };
    card.querySelectorAll('[data-mode]').forEach(b => b.onclick = () => accountCard(b.dataset.mode));
    card.querySelector('[data-close]').onclick = closeCard;
  });
}
function newPasswordCard() {
  openCard(`<h2>${t('newPass')}</h2><form class="auth" novalidate><input name="pass" type="password" autocomplete="new-password" placeholder="${t('passPh')}"><p class="auth-err" hidden></p><button class="btn" type="submit">${t('done')}</button></form>`, card => {
    const f = card.querySelector('form'), err = card.querySelector('.auth-err');
    f.onsubmit = async e => {
      e.preventDefault();
      if (f.pass.value.length < 6) { err.textContent = t('cloudErr.weakPass'); err.hidden = false; return; }
      try { await cloud.setPassword(f.pass.value); toast(t('passChanged'), true); closeCard(); } catch (er) { err.textContent = errText(er); err.hidden = false; }
    };
  });
}
async function leagueCard() {
  const daysLeft = 7 - Math.floor((Date.now() + 6 * 3600e3 - Date.parse(cloud.weekStart() + 'T00:00:00Z')) / 864e5);
  const frame = (tier, body) => `<span class="chi c14">${TIERS[tier]}</span><p class="kicker">${t('daysLeft', daysLeft)}</p><h2>${t('leagueTier')[tier]}</h2>
    <p class="tip">${t('leagueText')}</p>${body}
    ${cloud.signedIn() ? '' : `<div class="actions"><button class="btn" data-acc>${t('signIn')}</button></div>`}
    <div class="actions"><button class="btn ghost" data-close>${t('done')}</button></div>`;
  const wire = card => {
    card.querySelector('[data-close]').onclick = closeCard;
    card.querySelector('[data-acc]')?.addEventListener('click', () => accountCard());
  };
  openCard(frame(0, `<p class="tip">${t('lbLoading')}</p>`), wire);
  try {
    if (cloud.signedIn()) await syncNow().catch(() => { /* show the table anyway */ });
    const tier = await cloud.myTier(), rows = await cloud.league(tier), me = cloud.userId();
    const n = rows.length, up = Math.min(3, Math.ceil(n / 3)), down = n >= 5 ? Math.min(3, Math.floor(n / 3)) : 0;
    const body = !rows.length ? `<p class="tip">${t('lbEmpty')}</p>`
      : `<ol class="league">${rows.map((r, i) => `<li class="${r.id === me ? 'me' : ''} ${i < up && tier < 2 ? 'up' : i >= n - down && tier > 0 ? 'down' : ''}"><span>${i + 1}</span><b>${esc(r.name)}</b><i>${fmt(r.pts)}</i></li>`).join('')}</ol>
        <p class="tip small">${t('leagueRule')}</p>`;
    if ($('#overlay').hidden) return;
    openCard(frame(tier, body), wire);
  } catch {
    if (!$('#overlay').hidden) openCard(frame(0, `<p class="tip">${t('lbOffline')}</p>`), wire);
  }
}
// on start: a link from an e-mail signs in; a signed-in player gets the cloud copy merged in
(async () => {
  try {
    const link = await cloud.fromLink();
    if (link === 'recovery') newPasswordCard();
    else if (link === 'in') toast(t('signedInT'), true);
    else if (link) toast(t('cloudErr.' + link), true);
  } catch { /* offline */ }
  if (cloud.signedIn()) syncNow(true).then(() => { if (screen === 'menu') menu(); }).catch(() => { /* offline: next time */ });
})();
document.addEventListener('visibilitychange', () => { if (document.hidden && cloud.signedIn()) { clearTimeout(syncTimer); syncNow().catch(() => { /* next time */ }); } });

// ---------- the level constructor: a player builds a level and shares it as a code ----------
// The draft lives in its own key, so the cloud copy of the progress does not carry half-made levels.
const DRAFT_KEY = 'summa.draft';
const BRUSHES = [['ice', 1], ['ice2', 2], ['stone', 6], ['stone2', 7], ['lock', 3], ['portal', -1], ['erase', 0]];
let customCode = '';
const newDraft = () => ({ rule: 'sum', target: 12, moves: 20, score: 0, dv: 0, dc: 10, gems: 0, bombs: 0, fuse: 8, cells: Array(N * N).fill(0), portals: [] });
let draft = (() => { try { const d = JSON.parse(localStorage.getItem(DRAFT_KEY)); return d?.cells?.length === N * N ? { ...newDraft(), ...d } : newDraft(); } catch { return newDraft(); } })();
let brush = 1, portalFrom = -1;
const keepDraft = () => { try { localStorage.setItem(DRAFT_KEY, JSON.stringify(draft)); } catch { /* private mode */ } };
function draftLevel(d = draft) {
  const grid = f => Array.from({ length: N }, (_, r) => Array.from({ length: N }, (_, c) => f(d.cells[r * N + c])));
  return { rule: d.rule, target: d.target, moves: d.moves, timer: d.bombs ? d.fuse || 8 : 0, portals: d.portals.length ? d.portals.map(([a, b]) => [Math.floor(a / N), a % N, Math.floor(b / N), b % N]) : null,
    goals: { ...(d.score ? { score: d.score } : {}), ...(d.dv ? { digit: { v: d.dv, count: d.dc } } : {}), ...(d.gems ? { gems: d.gems } : {}), ...(d.bombs ? { timers: d.bombs } : {}) },
    ice: grid(v => v >= 6 ? 0 : v % 3), stones: grid(v => v >= 6 ? v - 5 : 0), locks: grid(v => v >= 3 && v < 6 ? 1 : 0) };
}
function draftFrom(L) {   // a level from a code back into the constructor, to change it
  const cells = Array.from({ length: N * N }, (_, i) => { const r = Math.floor(i / N), c = i % N, st = L.stones?.[r][c] || 0; return st ? 5 + st : (L.ice?.[r][c] || 0) + (L.locks?.[r][c] ? 3 : 0); });
  return { rule: L.rule, target: L.target, moves: L.moves, score: L.goals.score || 0, dv: L.goals.digit?.v || 0, dc: L.goals.digit?.count || 10, gems: L.goals.gems || 0, bombs: L.goals.timers || 0, fuse: L.timer || 8,
    cells, portals: (L.portals || []).map(([a, b, c, d]) => [a * N + b, c * N + d]) };
}
function playCustom(code) {
  const L = decodeLevel(code);
  if (!L) return toast(t('ctorBadCode'), true);
  customCode = encodeLevel(L);
  mode = 'custom'; challenge = null;
  begin(L, codeSeed(customCode));
}
function ctorCard() {
  const d = draft, [lo, hi] = CUSTOM_LIMITS[d.rule];
  d.target = Math.min(hi, Math.max(lo, d.target));
  const step = (key, label, val, shown = val) => `<div class="ed-step"><span>${label}</span><button data-dec="${key}" aria-label="−">−</button><b>${shown}</b><button data-inc="${key}" aria-label="+">+</button></div>`;
  const pcls = i => { const k = d.portals.findIndex(p => p.includes(i)); return k >= 0 ? ` portal p${k}` : i === portalFrom ? ' portal pend' : ''; };
  const cellCls = v => v >= 6 ? ` st${v - 5}` : `${v % 3 ? ` ice${v % 3}` : ''}${v >= 3 ? ' lk' : ''}`;
  openCard(`<span class="chi c${ruleChapter(d.rule)}">🛠️</span><h2>${t('ctorTitle')}</h2>
    <p class="ed-label">${t('ctorRule')}</p>
    <div class="seg ed-rules">${RULE_KEYS.map(r => `<button data-rule="${r}" class="${r === d.rule ? 'on' : ''}">${OP[r]}</button>`).join('')}</div>
    <p class="tip small">${ruleText(d.rule, d.target)}</p>
    ${step('target', t('ctorTarget'), d.target)}${step('moves', t('ctorMoves'), d.moves)}
    <p class="ed-label">${t('ctorGoals')}</p>
    ${step('score', t('ctorScore'), d.score, d.score ? fmt(d.score) : t('off'))}
    ${step('dv', t('ctorDigit'), d.dv, d.dv || t('off'))}${d.dv ? step('dc', t('ctorCount'), d.dc) : ''}
    ${step('gems', t('ctorGems'), d.gems, d.gems || t('off'))}${step('bombs', t('ctorBombs'), d.bombs, d.bombs || t('off'))}
    <p class="ed-label">${t('ctorBoard')}</p>
    <div class="ed-brushes">${BRUSHES.map(([id, v]) => `<button data-brush="${v}" class="b-${id}${v === brush ? ' on' : ''}">${t('brush.' + id)}</button>`).join('')}</div>
    <div class="ed-grid">${d.cells.map((v, i) => `<button data-i="${i}" class="ed-cell${cellCls(v)}${pcls(i)}" aria-label="${Math.floor(i / N) + 1}-${i % N + 1}"></button>`).join('')}</div>
    <p class="auth-err" hidden></p>
    <div class="actions"><button class="btn" data-play>${t('ctorPlay')}</button>
      <div class="row"><button class="btn ghost" data-share>${t('share')}</button><button class="btn ghost" data-code>${t('ctorCode')}</button></div>
      <div class="row"><button class="btn ghost" data-clear>${t('ctorClear')}</button><button class="btn ghost" data-close>${t('done')}</button></div></div>`, card => {
    const redraw = () => { const y = $('#card').scrollTop; keepDraft(); ctorCard(); $('#card').scrollTop = y; };
    const LIM = { target: [lo, hi, 1], moves: [5, 60, 1], score: [0, 25000, 500], dv: [0, 9, 1], dc: [1, 40, 1], gems: [0, 5, 1], bombs: [0, 3, 1] };
    card.querySelectorAll('[data-rule]').forEach(b => b.onclick = () => { d.rule = b.dataset.rule; d.target = Math.round((CUSTOM_LIMITS[d.rule][0] + CUSTOM_LIMITS[d.rule][1]) / 2); redraw(); });
    card.querySelectorAll('[data-dec],[data-inc]').forEach(b => b.onclick = () => {
      const k = b.dataset.dec || b.dataset.inc, [a, z, s] = LIM[k];
      d[k] = Math.min(z, Math.max(a, d[k] + (b.dataset.dec ? -s : s)));
      redraw();
    });
    card.querySelectorAll('[data-brush]').forEach(b => b.onclick = () => { brush = +b.dataset.brush; portalFrom = -1; redraw(); });
    card.querySelectorAll('[data-i]').forEach(b => b.onclick = () => {
      const i = +b.dataset.i, k = d.portals.findIndex(p => p.includes(i));
      if (brush === -1) {
        if (k >= 0) d.portals.splice(k, 1);
        else if (portalFrom === i) portalFrom = -1;
        else if (portalFrom >= 0) { d.portals.push([portalFrom, i]); d.cells[portalFrom] = d.cells[portalFrom] >= 6 ? 0 : d.cells[portalFrom]; d.cells[i] = d.cells[i] >= 6 ? 0 : d.cells[i]; portalFrom = -1; }
        else if (d.portals.length >= 3) return toast(t('portalsMax'));
        else portalFrom = i;
      } else {
        if (brush >= 6 && k >= 0) d.portals.splice(k, 1);          // a stone cannot stand on a portal
        d.cells[i] = d.cells[i] === brush ? 0 : brush;
      }
      redraw();
    });
    const err = card.querySelector('.auth-err');
    const ready = () => {
      const code = encodeLevel(draftLevel());
      if (decodeLevel(code)) return code;
      err.textContent = t('ctorNoGoal'); err.hidden = false; return null;
    };
    card.querySelector('[data-play]').onclick = () => { const c = ready(); if (c) { closeCard(); playCustom(c); } };
    card.querySelector('[data-share]').onclick = () => { const c = ready(); if (c) { customCode = c; share('ctor'); } };
    card.querySelector('[data-code]').onclick = codeCard;
    card.querySelector('[data-clear]').onclick = () => { draft = newDraft(); portalFrom = -1; keepDraft(); ctorCard(); };
    card.querySelector('[data-close]').onclick = closeCard;
  });
}
function codeCard() {
  openCard(`<span class="chi c0">🔑</span><h2>${t('ctorCode')}</h2><p class="tip">${t('ctorCodeText')}</p>
    <form class="auth" novalidate><input name="code" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="${t('ctorCodePh')}">
    <p class="auth-err" hidden></p><button class="btn" type="submit">${t('ctorPlay')}</button></form>
    <div class="actions"><div class="row"><button class="btn ghost" data-edit>${t('ctorEditCode')}</button><button class="btn ghost" data-close>${t('cancel')}</button></div></div>`, card => {
    const f = card.querySelector('form'), err = card.querySelector('.auth-err');
    const read = () => { const L = decodeLevel(f.code.value); if (!L) { err.textContent = t('ctorBadCode'); err.hidden = false; } return L; };
    f.onsubmit = e => { e.preventDefault(); if (read()) { closeCard(); playCustom(f.code.value); } };
    card.querySelector('[data-edit]').onclick = () => { const L = read(); if (L) { draft = draftFrom(L); keepDraft(); ctorCard(); } };
    card.querySelector('[data-close]').onclick = closeCard;
  });
}
// a link with a level (…/#lvl=CODE) opens it
function readLevelLink() {
  const m = /^#lvl=([\w-]+)$/.exec(location.hash);
  if (!m) return;
  history.replaceState(null, '', location.pathname + location.search);
  const L = decodeLevel(m[1]);
  if (!L) return toast(t('ctorBadCode'), true);
  openCard(`<span class="chi c${L.chapter}">🎁</span><p class="kicker">${t('customKicker')}</p><h2>${t('friendLvl')}</h2>
    <p>${t('friendLvlText')}</p>
    <div class="rule-box"><div class="target"><i>${OP[L.rule]}</i><b>${L.target}</b></div><span>${ruleText(L.rule, L.target)}</span></div>
    <div class="actions"><button class="btn" data-accept>${t('ctorPlay')}</button><button class="btn ghost" data-close>${t('notNow')}</button></div>`, card => {
    card.querySelector('[data-accept]').onclick = () => { closeCard(); playCustom(m[1]); };
    card.querySelector('[data-close]').onclick = closeCard;
  });
}
function customWin() {
  const s = game.stars();
  sfx.win?.(); confetti();
  openCard(`<span class="chi c${level.chapter}">🛠️</span><p class="kicker">${t('customLvl')}</p><h2>${t('customWon')}</h2>${starsHtml(s)}
    <div class="stats"><div><small>${t('points')}</small><b>${game.score}</b></div><div><small>${t('movesStat')}</small><b>${game.moves}</b></div></div>
    <p class="tip small">${t('customNoPrize')}</p>
    <div class="actions"><button class="btn" data-share>${t('share')}</button>
      <div class="row"><button class="btn ghost" data-again>${t('again')}</button><button class="btn ghost" data-edit>${t('ctorEdit')}</button></div>
      <button class="btn ghost" data-menu>${t('toMenu')}</button></div>`, card => {
    card.querySelector('[data-share]').onclick = () => share('custom');
    card.querySelector('[data-again]').onclick = () => { closeCard(); again(); };
    card.querySelector('[data-edit]').onclick = () => { draft = draftFrom(level); keepDraft(); ctorCard(); };
    card.querySelector('[data-menu]').onclick = () => { closeCard(); menu(); };
  });
}

// ---------- sharing and friend challenges ----------
const starsTxt = s => '⭐'.repeat(s);
function shareText(kind) {
  if (kind === 'marathon') return t('shareMarathon', save.marathon, SITE);
  if (kind === 'endless') return t('shareEndless', save.endless, SITE);
  if (kind === 'ctor') return t('shareCustom', `${SITE}/#lvl=${customCode}`);
  if (kind === 'custom') return t('shareCustomWon', starsTxt(game.stars()), game.score, `${SITE}/#lvl=${customCode}`);
  const url = `${SITE}/?c=${level.n}-${seed}-${game.score}`;
  if (kind === 'daily') { const [, m, d] = today().split('-'); return t('shareDaily', `${d}.${m}`, starsTxt(game.stars()), game.score, save.streak.count, url); }
  return t('shareLevel', level.n, starsTxt(game.stars()), game.score, url);
}
async function copyText(text) {
  try { await navigator.clipboard.writeText(text); return true; } catch { /* no permission */ }
  try {
    const ta = document.createElement('textarea');
    ta.value = text; ta.style.position = 'fixed'; ta.style.opacity = '0';
    document.body.append(ta); ta.select();
    const ok = document.execCommand('copy'); ta.remove(); return ok;
  } catch { return false; }
}
async function share(kind) {
  const text = shareText(kind);
  if (navigator.share) {
    try { await navigator.share({ text }); unlock('share'); return; }
    catch (e) { if (e?.name === 'AbortError') return; }
  }
  if (await copyText(text)) { toast(t('copied'), true); unlock('share'); return; }
  // nothing worked: show the text so it can be copied by hand
  const back = $('#card').innerHTML;
  const holder = document.createElement('div');
  holder.className = 'share-box';
  holder.innerHTML = `<p>${t('copyHere')}</p><textarea readonly rows="4"></textarea>`;
  holder.querySelector('textarea').value = text;
  if (!$('#overlay').hidden && back) $('#card').querySelector('.actions')?.before(holder);
  else openCard(`<h2>${t('share')}</h2>${holder.outerHTML}<div class="actions"><button class="btn" data-close>${t('gotIt')}</button></div>`, c => { c.querySelector('textarea').value = text; });
}
function challengeHtml(won) {
  if (!challenge || mode !== 'level' || level.n !== challenge.n) return '';
  const ahead = won && game.score > challenge.score;
  return `<div class="vs${ahead ? ' win' : ''}"><span>⚔️ ${t('vs', challenge.score, game.score)}</span><b>${ahead ? t('youWin') : t('friendAhead')}</b></div>`;
}
function readChallenge() {
  const q = new URLSearchParams(location.search).get('c');
  if (q === null) return;
  history.replaceState(null, '', location.pathname + location.hash);
  const m = /^(\d+)-(\d+)-(\d+)$/.exec(q);
  if (!m) return;
  const [n, s, score] = [+m[1], +m[2], +m[3]];
  if (n < 1 || n > LEVELS.length) return;
  openCard(`<span class="chi c${LEVELS[n - 1].chapter} vs-i">⚔️</span><p class="kicker">${t('levelN', n)} · ${chName(LEVELS[n - 1].chapter)}</p><h2>${t('chTitle')}</h2>
    <p>${t('chText', score, n)}</p>
    <div class="actions"><button class="btn" data-accept>${t('accept')}</button><button class="btn ghost" data-close>${t('notNow')}</button></div>`, card => {
    card.querySelector('[data-accept]').onclick = () => { closeCard(); challenge = { n, seed: s, score }; start(n, s); };
  });
}

// ---------- leaderboard: the Supabase table `scores`; the public key only lets anyone read it and add a row ----------
const LB_URL = 'https://fjlcgcxkbuggcvltvgcn.supabase.co/rest/v1/scores';
const LB_KEY = 'sb_publishable_p96mfNW9ZhmDIvI-o-AnUQ_uJuk_hom';
const LB_MODES = ['daily', 'marathon', 'endless'];
const bishkekDay = () => new Date(Date.now() + 6 * 3600e3).toISOString().slice(0, 10);   // the table counts days in Bishkek time
const posted = new Set();                              // results already sent from this page: no double posts
const postBtn = (mode, score) => score > 0 && !posted.has(`${mode}:${score}`) ? `<button class="btn ghost slim" data-post="${mode}" data-score="${score}">🏅 ${t('lbPost')}</button>` : '';

async function lbTop(mode) {
  let q = `?select=name,score&mode=eq.${mode}&order=score.desc&limit=100`;
  if (mode === 'daily') q += `&day=eq.${bishkekDay()}`;
  const r = await fetch(LB_URL + q, { headers: { apikey: LB_KEY } });
  if (!r.ok) throw new Error(r.status);
  const best = new Map();                              // one line per name: its best result
  for (const x of await r.json()) if (!best.has(x.name)) best.set(x.name, x.score);
  return [...best].slice(0, 20);
}
function nameCard(then) {
  openCard(`<span class="chi c0">🏅</span><h2>${t('lbNameTitle')}</h2><p>${t('lbNameText')}</p>
    <input id="lb-name" class="name-in" maxlength="16" autocomplete="nickname" value="${esc(save.name)}" placeholder="${t('lbNamePh')}">
    <p class="tip" id="lb-err" hidden>${t('lbNameErr')}</p>
    <div class="actions"><button class="btn" data-ok>${t('done')}</button><button class="btn ghost" data-close>${t('cancel')}</button></div>`, card => {
    const inp = card.querySelector('#lb-name');
    const ok = () => {
      const v = inp.value.replace(/\s+/g, ' ').trim();
      if (v.length < 2 || v.length > 16) { card.querySelector('#lb-err').hidden = false; return; }
      save.name = v; store(); closeCard(); then?.();
    };
    card.querySelector('[data-ok]').onclick = ok;
    inp.onkeydown = e => { if (e.key === 'Enter') ok(); };
    setTimeout(() => inp.focus(), 50);
  });
}
async function postScore(mode, score) {
  if (!save.name) return nameCard(() => postScore(mode, score));
  const k = `${mode}:${score}`;
  if (posted.has(k)) return lbCard(mode);
  try {
    const r = await fetch(LB_URL, { method: 'POST', headers: { apikey: LB_KEY, 'Content-Type': 'application/json', Prefer: 'return=minimal' }, body: JSON.stringify({ mode, name: save.name, score }) });
    if (!r.ok) throw new Error(r.status);
    posted.add(k);
    toast(t('lbSent'), true);
    lbCard(mode);
  } catch { toast(t('lbOffline'), true); }
}
async function lbCard(mode = 'daily') {
  const tabs = `<div class="seg lb-tabs">${LB_MODES.map(m => `<button data-m="${m}" class="${m === mode ? 'on' : ''}" aria-pressed="${m === mode}">${t('lbTab.' + m)}</button>`).join('')}</div>`;
  const frame = body => `<span class="chi c0">🏅</span><h2>${t('lbTitle')}</h2>${tabs}<div class="lb">${body}</div>
    <p class="tip">${save.name ? `${t('lbYou')}: <b>${esc(save.name)}</b> · <button class="link" data-rename>${t('lbRename')}</button>` : `<button class="link" data-rename>${t('lbSetName')}</button>`}</p>
    <div class="actions"><button class="btn" data-close data-go>${t('done')}</button></div>`;
  const wire = card => {
    for (const b of card.querySelectorAll('[data-m]')) b.onclick = () => lbCard(b.dataset.m);
    card.querySelector('[data-rename]').onclick = () => nameCard(() => lbCard(mode));
  };
  openCard(frame(`<p class="tip">${t('lbLoading')}</p>`), wire);
  let rows;
  try { rows = await lbTop(mode); } catch { rows = null; }
  if ($('#overlay').hidden || !$('#card .lb-tabs [data-m="' + mode + '"].on')) return;   // the player moved on meanwhile
  const body = rows === null ? `<p class="tip">${t('lbOffline')}</p>`
    : !rows.length ? `<p class="tip">${t('lbEmpty')}</p>`
    : `<ol>${rows.map(([name, score], i) => `<li class="${name === save.name ? 'me' : ''}"><span>${['🥇', '🥈', '🥉'][i] || i + 1}</span><b>${esc(name)}</b><i>${fmt(score)}</i></li>`).join('')}</ol>`;
  openCard(frame(body), wire);
}
const esc = x => String(x).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

// leaving endless mode: the result, with a way to put it on the leaderboard
function endlessEnd() {
  endlessSave();
  const got = paid ? 0 : Math.floor(game.score / 1000); paid = true;
  if (got) earn(got);
  if (!paidLeague) { paidLeague = true; leaguePts(Math.floor(game.score / 200)); }
  openCard(`<span class="chi c0 zen">🧘</span><p class="kicker">${t('endless')}</p><h2>${t('endlessOver')}</h2>
    <div class="stats"><div><small>${t('points')}</small><b>${game.score}</b></div><div><small>${t('chainsStat')}</small><b>${game.chains}</b></div><div><small>${t('recordStat')}</small><b>${save.endless}</b></div></div>
    ${got ? `<p class="coins-won">${t('coinsWon', got)}</p>` : ''}
    <div class="actions"><button class="btn" data-menu>${t('toMenu')}</button>
      <div class="row"><button class="btn ghost" data-again>${t('again')}</button>${postBtn('endless', game.score)}</div></div>`, card => {
    card.querySelector('[data-menu]').onclick = () => { closeCard(); menu(); };
    card.querySelector('[data-again]').onclick = () => { closeCard(); startEndless(); };
  });
}

// ---------- end of a level ----------
const starsHtml = s => `<div class="big-stars">${[1, 2, 3].map(i => `<span class="${i <= s ? 'on' : ''}">★</span>`).join('')}</div>`;
function win() {
  snap = null; updateHud();
  vibrate('win');
  if (mode === 'custom') return customWin();   // a player's level gives no stars, coins or league points
  save.stats.levelsWon++;
  if (mode === 'daily') return dailyWin();
  const s = game.stars(), n = level.n;
  const first = !starsOf(n);
  const got = (first ? 5 : 0) + 5 * Math.max(0, s - starsOf(n)) || 1;   // new stars pay, a replay gives a coin
  save.stars[n] = Math.max(starsOf(n), s);
  save.stats['w' + level.chapter] = (save.stats['w' + level.chapter] || 0) + 1;
  earn(got);
  leaguePts(10 + 5 * s);
  save.best[n] = Math.max(save.best[n] || 0, game.score);
  progress('levels');
  if (s === 3) progress('stars3');
  if (!used.hint) progress('nohint');
  if (level.chapter >= 5 && !used.hint && !used.undo && !used.boost) unlock('nohelp');
  checkAch();
  store();
  sfx.win();
  const last = n === LEVELS.length;
  const chapterDone = level.k === 9 && first;
  confetti();
  openCard(`<p class="kicker">${t('levelN', n)}</p>
    <h2>${last ? t('gameDone') : chapterDone ? t('chapterDone', chName(level.chapter)) : t('winTitles')[s]}</h2>
    ${starsHtml(s)}
    <div class="stats"><div><small>${t('points')}</small><b>${game.score}</b></div><div><small>${t('movesLeftStat')}</small><b>${game.moves}</b></div><div><small>${t('recordStat')}</small><b>${save.best[n]}</b></div></div>
    <p class="coins-won">${t('coinsWon', got)}</p>
    ${challengeHtml(true)}
    ${s < 3 ? `<p class="tip">${t('tip3')}</p>` : ''}
    <div class="actions">
      ${last ? '' : `<button class="btn" data-next>${t('next')}</button>`}
      <div class="row"><button class="btn ghost" data-again>${t('again')}</button><button class="btn ghost" data-map>${t('toLevels')}</button></div>
      <button class="btn ghost slim" data-share="level">📣 ${t('share')}</button>
    </div>`, card => {
    card.querySelector('[data-next]')?.addEventListener('click', () => { closeCard(); start(n + 1); });
    card.querySelector('[data-again]').onclick = () => { closeCard(); again(); };
    card.querySelector('[data-map]').onclick = () => { closeCard(); map(); };
  });
}
function dailyWin() {
  const s = game.stars(), d = today(), st = save.streak;
  const got = save.daily[d] ? 1 : 15;
  save.daily[d] = Math.max(save.daily[d] || 0, s);
  earn(got);
  leaguePts(30);
  if (st.last !== d) {                                 // the streak grows once a day
    st.count = st.last === dateOf(dayNum() - 1) ? st.count + 1 : 1;
    st.last = d; st.best = Math.max(st.best, st.count);
    if (st.count % 7 === 0) { save.bonusHints += 1; toast(t('streakBonus', st.count), true); }
  }
  progress('daily');
  checkAch();
  store(); sfx.win(); confetti();
  openCard(`<p class="kicker">${t('daily')}</p><h2>${t('solved')}</h2>
    ${starsHtml(s)}
    <div class="stats"><div><small>${t('points')}</small><b>${game.score}</b></div><div><small>${t('movesLeftStat')}</small><b>${game.moves}</b></div><div><small>${t('streakStat')}</small><b>🔥 ${st.count}</b></div></div>
    <p class="coins-won">${t('coinsWon', got)}</p>
    <p class="tip">${t('newTomorrow')}</p>
    <div class="actions"><button class="btn" data-menu>${t('toMenu')}</button>
      <div class="row"><button class="btn ghost" data-again>${t('again')}</button><button class="btn ghost slim" data-share="daily">📣 ${t('share')}</button></div>
      ${challenge ? '' : postBtn('daily', game.score)}</div>`, card => {
    card.querySelector('[data-menu]').onclick = () => { closeCard(); menu(); };
    card.querySelector('[data-again]').onclick = () => { closeCard(); startDaily(); };
  });
}
function marathonEnd() {
  const rec = game.score > save.marathon;
  const old = save.marathon;
  if (rec) { save.marathon = game.score; sfx.win(); confetti(); vibrate('win'); } else { sfx.lose(); vibrate('lose'); }
  progress('marathon');
  const got = paid ? 0 : Math.floor(game.score / 500); paid = true;
  if (got) earn(got);
  if (!paidLeague) { paidLeague = true; leaguePts(Math.floor(game.score / 100)); }
  checkAch(); store();
  openCard(`<span class="chi c0">∞</span><p class="kicker">${t('marathonOver')}</p><h2>${rec ? t('newRecord') : t('outOfMoves')}</h2>
    <div class="stats"><div><small>${t('points')}</small><b>${game.score}</b></div><div><small>${rec ? t('prevRecord') : t('recordStat')}</small><b>${rec ? old : save.marathon}</b></div></div>
    ${got ? `<p class="coins-won">${t('coinsWon', got)}</p>` : ''}
    <p class="tip">${rec ? t('beatAgain') : t('shortOf', save.marathon - game.score)}</p>
    <div class="actions"><button class="btn" data-again>${t('again')}</button>
      <div class="row"><button class="btn ghost" data-menu>${t('toMenu')}</button>${save.marathon ? `<button class="btn ghost slim" data-share="marathon">📣 ${t('share')}</button>` : ''}</div>
      ${postBtn('marathon', game.score)}</div>`, card => {
    card.querySelector('[data-again]').onclick = () => { closeCard(); startMarathon(); };
    card.querySelector('[data-menu]').onclick = () => { closeCard(); menu(); };
  });
}
function lose() {
  snap = null; updateHud();
  if (mode === 'marathon') return marathonEnd();
  sfx.lose(); vibrate('lose');
  const boom = game.boom;
  const list = game.goals().map(g => `<li class="${g.done ? 'done' : 'miss'}">${goalIcon(g)}<span>${goalText(g, true).replace(/\s\(\d+\)$/, '')}${g.done ? ' ✓' : ` — ${g.left !== undefined ? t('leftN', g.left) : t('ofN', g.have, g.need)}`}</span></li>`).join('');
  openCard(`<p class="kicker">${mode === 'daily' ? t('daily') : mode === 'custom' ? t('customLvl') : t('levelN', level.n)}</p>
    <h2>${boom ? t('boomTitle') : t('outOfMoves')}</h2>
    <p>${boom ? t('boomText') : t('almost')}</p>
    <ul>${list}</ul>
    ${challengeHtml(false)}
    <p class="tip">${t('loseTip')}</p>
    <div class="actions">
      <button class="btn" data-again>${t('again')}</button>
      <button class="btn ghost" data-map>${mode === 'daily' ? t('toMenu') : mode === 'custom' ? t('ctorEdit') : t('toLevels')}</button>
    </div>`, card => {
    card.querySelector('[data-again]').onclick = () => { closeCard(); again(); };
    card.querySelector('[data-map]').onclick = () => { if (mode === 'custom') { draft = draftFrom(level); keepDraft(); return ctorCard(); } closeCard(); mode === 'daily' ? menu() : map(); };
  });
}

// ---------- settings ----------
function settingsCard() {
  const tog = id => `<button class="set-row" data-tog="${id}" role="switch" aria-checked="${!!save[id]}"><span>${t('set.' + id)}</span><i class="sw${save[id] ? ' on' : ''}"></i></button>`;
  const seg = (key, opts, cur) => `<div class="seg" data-seg="${key}">${opts.map(([v, label]) => `<button data-v="${v}" class="${v === cur ? 'on' : ''}" aria-pressed="${v === cur}">${label}</button>`).join('')}</div>`;
  openCard(`<span class="chi gear-i">⚙</span><h2>${t('settings')}</h2>
    <div class="settings">
      <button class="set-row" data-account><span>☁️ ${t('account')}</span><small>${cloud.signedIn() ? cloud.email() : t('signInShort')}</small></button>
      ${tog('sound')}${tog('music')}${tog('vibrate')}
      <p class="set-label">${t('look')}</p>
      ${seg('look', [['classic', t('lookClassic')], ['bright', t('lookBright')]], save.look)}
      <p class="set-label">${t('theme')}</p>
      ${seg('theme', [['auto', t('themeAuto')], ['light', t('themeLight')], ['dark', t('themeDark')]], save.theme)}
      <p class="set-label">${t('lang')}</p>
      ${seg('lang', [['ky', 'Кыргызча'], ['ru', 'Русский'], ['en', 'English']], getLang())}
    </div>
    <p class="links"><button class="link" data-how>${t('howToPlay')}</button> · <a class="link" href="privacy.html">${t('privacy')}</a></p>
    <div class="actions"><button class="btn" data-close data-go>${t('done')}</button></div>`, card => {
    for (const b of card.querySelectorAll('[data-tog]')) b.onclick = () => {
      const id = b.dataset.tog;
      save[id] = !save[id]; store();
      if (id === 'music') save.music ? musicStart() : musicStop();
      if (id === 'sound' && save.sound) sfx.pick(3);
      if (id === 'vibrate' && save.vibrate) vibrate('ok');
      settingsCard();
    };
    for (const box of card.querySelectorAll('[data-seg]')) for (const b of box.querySelectorAll('button')) b.onclick = () => {
      const v = b.dataset.v;
      if (box.dataset.seg === 'theme') { save.theme = v; store(); applyLook(); }
      else if (box.dataset.seg === 'look') { save.look = v; store(); applyLook(); }
      else { save.lang = v; store(); applyLang(); relabel(); }
      settingsCard();
    };
    card.querySelector('[data-how]').onclick = () => rulesCard(screen === 'game' && level ? level.chapter : 0);
    card.querySelector('[data-account]').onclick = () => accountCard();
  });
}
// after a language change: draw the visible screen again in the new language
function relabel() {
  if (screen === 'menu') menu();
  else if (screen === 'map') { const y = window.scrollY; map(); window.scrollTo(0, y); }
  else if (game) { setTitle(); setRule(); lastGoals = ''; updateHud(); }
}

// ---------- buttons ----------
$('#marathon').onclick = startMarathon;
$('#endless').onclick = startEndless;
$('#daily').onclick = startDaily;
$('#tasks').onclick = tasksCard;
$('#achs').onclick = achCard;
$('#shop').onclick = shopCard;
$('#league').onclick = () => leagueCard();
$('#stats').onclick = statsCard;
$('#ctor').onclick = () => ctorCard();
$('#lb').onclick = () => lbCard();
$('#settings-m').onclick = settingsCard;
$('#settings').onclick = () => { if (!busy) settingsCard(); };
$('#play').onclick = () => { const n = nextLevel(); totalStars() ? map() : start(n); };
$('#map-back').onclick = menu;
$('#to-map').onclick = () => {
  clearHint(); setHammer(false); handHide(); tut = null;
  if (mode === 'endless' && game?.chains && !busy) return endlessEnd();
  mode === 'level' ? map() : menu();
};
$('#restart').onclick = () => { if (!busy) again(); };
document.addEventListener('keydown', e => {
  if (e.key === 'Escape' && !$('#overlay').hidden) $('#overlay [data-go], #overlay [data-map], #overlay [data-close]')?.click();
});

// ---------- the app: offline cache and install button ----------
if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => { /* no offline mode */ });
let installEvent = null;
const standalone = () => matchMedia('(display-mode: standalone)').matches || navigator.standalone;
const isIOS = /iPhone|iPad|iPod/.test(navigator.userAgent);
window.addEventListener('beforeinstallprompt', e => { e.preventDefault(); installEvent = e; $('#install').hidden = false; });
window.addEventListener('appinstalled', () => { $('#install').hidden = true; toast(t('installed')); });
if (isIOS && !standalone()) $('#install').hidden = false;
const APK_RELEASED = true;   // the signed .apk is on the Releases page
if (APK_RELEASED && /Android/.test(navigator.userAgent) && !standalone()) $('#apk').hidden = false;
$('#install').onclick = async () => {
  if (installEvent) { installEvent.prompt(); const r = await installEvent.userChoice; if (r.outcome === 'accepted') $('#install').hidden = true; installEvent = null; return; }
  openCard(`<span class="chi c0">📲</span><p class="kicker">${t('installKicker')}</p><h2>${t('installTitle')}</h2>
    <ul class="tips">
      <li><span class="gi tip-i">1</span>${t('install1')}</li>
      <li><span class="gi tip-i">2</span>${t('install2')}</li>
      <li><span class="gi tip-i">3</span>${t('install3')}</li>
    </ul>
    <div class="actions"><button class="btn" data-go data-close>${t('gotIt')}</button></div>`);
};

// hooks for automated tests
window.summa = {
  start, startMarathon, startDaily, startEndless, rulesCard, map, menu, submit, undo, settingsCard, tasksCard, achCard, share, todayTasks,
  get game() { return game; }, set game(g) { /* set by start */ }, save, LEVELS,
};
applyLook();
applyLang();
checkAch(true);                                         // old progress unlocks its achievements without a burst of toasts
menu();
readChallenge();
readLevelLink();
window.addEventListener('hashchange', readLevelLink);

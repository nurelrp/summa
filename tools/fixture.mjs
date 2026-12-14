// Records app/test/fixture.json from logic.js: the Flutter tests check that logic.dart gives exactly the same
// random numbers, levels and games. Run after any change to logic.js: node tools/fixture.mjs
import { writeFileSync } from 'node:fs';
import { rng, LEVELS, buildLevels, Game, N, encodeLevel, decodeLevel, codeSeed } from '../logic.js';
import { best } from './bot.mjs';

const GAMES = [1, 15, 27, 38, 47, 56, 64, 75, 86, 93, 97, 99, 105, 108, 111, 113, 116, 122, 125, 129, 133, 138, 141, 142, 144, 147, 150, ...(process.env.FIXTURE_NEW ? process.env.FIXTURE_NEW.split(',').map(Number) : [])];
const r = rng(12345);
const seq = Array.from({ length: 20 }, () => r());
const flat = g => g ? g.flat().join('') : null;
const levels = LEVELS.map(L => ({ n: L.n, rule: L.rule, target: L.target, moves: L.moves, timer: L.timer, goals: L.goals, ice: flat(L.ice), stones: flat(L.stones), locks: flat(L.locks), ...(L.portals ? { portals: L.portals.map(p => p.join(',')).join(';') } : {}) }));
const board = g => g.board.flat().map(t => !t ? '.' : t.t === 'stone' ? `S${t.hp}` : t.t === 'gem' ? 'G' : `${t.v}${t.lock ? 'L' : ''}${t.timer ? `T${t.timer}` : ''}${t.bomb ? 'B' : ''}${t.x2 ? 'X' : ''}`).join(' ');
const games = GAMES.map(n => {
  const seed = 777 + n, g = new Game(buildLevels()[n - 1], seed), steps = [board(g)];
  for (let i = 0; i < 6 && !g.won() && !g.lost(); i++) {
    const p = best(g); if (!p) break;
    g.play(p);
    steps.push(`${p.map(q => `${q.r},${q.c}`).join(';')}|${g.score}|${g.moves}|${board(g)}`);
  }
  return { n, seed, steps };
});
// level codes: the code of a level, its board from the code's seed, and broken codes that must be refused
const codes = [4, 25, 70, 113, 125, 134, 146].map(n => { const code = encodeLevel(LEVELS[n - 1]), L = decodeLevel(code); return { n, code, seed: codeSeed(code), board: board(new Game(L, codeSeed(code))) }; });
const badCodes = ['', 'xyz', codes[0].code.slice(0, -1) + (codes[0].code.endsWith('A') ? 'B' : 'A'), codes[1].code + 'AA'];
writeFileSync(new URL('../app/test/fixture.json', import.meta.url), JSON.stringify({ seq, levels, games, codes, badCodes }));
console.log(`fixture: ${levels.length} levels, ${games.length} games`);

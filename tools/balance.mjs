// Level balancing: a bot plays every level many times and finds the fewest moves it can still win with.
// Run: node tools/balance.mjs            → prints a new MOVES table for logic.js
//      node tools/balance.mjs from 61     → balances only levels 61 and up, keeps the rest
//      node tools/balance.mjs from 91 to 100 → balances only levels 91…100
//      node tools/balance.mjs check      → win rate of the bot with the current MOVES
import { LEVELS, MOVES } from '../logic.js';
import { playOut } from './bot.mjs';

const RUNS = 30;
// the bot must win this often: generous at the start of a chapter, tight at its end
const goal = L => 0.92 - L.k * 0.035;

function winRate(L, moves, runs = RUNS) {
  let wins = 0;
  for (let i = 0; i < runs; i++) if (playOut(L, moves, 7 + i * 101 + L.n * 9973).won()) wins++;
  return wins / runs;
}

if (process.argv[2] === 'check') {
  for (const L of LEVELS) console.log(`level ${L.n} (${L.rule} ${L.target}) bot moves ${MOVES[L.n - 1]}: bot wins ${Math.round(winRate(L, MOVES[L.n - 1]) * 100)}%, players get ${L.moves}`);
} else {
  const from = process.argv[2] === 'from' ? +process.argv[3] : 1;
  const to = process.argv[4] === 'to' ? +process.argv[5] : Infinity;
  const table = [];
  for (const L of LEVELS) {
    if (L.n < from || L.n > to) { table.push(MOVES[L.n - 1]); continue; }
    let lo = 4, hi = 40;
    if (winRate(L, hi, 10) < .3) { console.error(`level ${L.n}: too hard even with ${hi} moves`); table.push(hi); continue; }
    while (lo < hi) { const m = (lo + hi) >> 1; if (winRate(L, m) >= goal(L)) hi = m; else lo = m + 1; }
    table.push(lo);
    console.error(`level ${L.n} (${L.rule} ${L.target}, goals ${Object.keys(L.goals).join('+')}): ${lo} moves`);
  }
  console.log(JSON.stringify(table));
}

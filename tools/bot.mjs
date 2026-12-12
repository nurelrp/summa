// A simple greedy bot: from many valid chains it picks the one that helps this level's goals most.
import { Game, N } from '../logic.js';

export function value(g, path) {
  const goals = g.L.goals, inPath = new Set(path.map(p => p.r * N + p.c));
  const iceW = goals.ice && g.iceLeft() <= 3 ? 20 : 6;           // the last few ice cells matter most
  let v = path.length;
  if (goals.score) v += path.length * path.length / 3;
  for (const p of path) {
    const t = g.board[p.r][p.c];
    if (goals.ice && g.ice[p.r][p.c] > 0) v += iceW;
    if (goals.digit && t.v === goals.digit.v) v += 3;
    if (t.bomb) v += 7;
    if (t.x2) v += 2;
    if (t.timer) v += 12 + (10 - t.timer) * 4;        // a ticking bomb close to zero is urgent
    if (goals.ice) {                                   // freeing the neighbours of ice cells brings new digits next to them
      for (let dr = -1; dr <= 1; dr++) for (let dc = -1; dc <= 1; dc++) {
        const r = p.r + dr, c = p.c + dc;
        if ((dr || dc) && g.ice[r]?.[c] > 0 && !inPath.has(r * N + c)) v += 1;
      }
    }
    if (goals.gems) {                                  // clearing under a gem brings it closer to the bottom
      for (let r = p.r - 1; r >= 0; r--) {
        const above = g.board[r][p.c];
        if (above?.t === 'stone') break;
        if (above?.t === 'gem') { v += 6 + r * r; break; }
      }
    }
  }
  if (goals.locks) {                                  // locks opened by this chain
    const near = new Set();
    for (const p of path) for (const [dr, dc] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const r = p.r + dr, c = p.c + dc;
      if (g.board[r]?.[c]?.lock) near.add(r * N + c);
    }
    v += near.size * (g.locksLeft() <= 3 ? 14 : 7);
  }
  if (goals.stones) {
    const near = new Set();
    for (const p of path) for (const [dr, dc] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const t = g.board[p.r + dr]?.[p.c + dc];
      if (t?.t === 'stone' && !inPath.has((p.r + dr) * N + p.c + dc)) near.add(t.id);
    }
    v += near.size * 5;
  }
  return v;
}

export function best(g) {
  const cands = g.paths(400, 7, 8);
  let b = null, bv = -1;
  for (const p of cands) { const v = value(g, p); if (v > bv) { bv = v; b = p; } }
  return b;
}

export function playOut(L, moves, seed) {
  const g = new Game({ ...L, moves }, seed);
  while (!g.won() && g.moves > 0) { const p = best(g); if (!p) break; g.play(p); }
  return g;
}

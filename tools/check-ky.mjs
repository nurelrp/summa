// Every Russian text of the website has a Kyrgyz one of the same shape: Kyrgyz is shown whole or not at all.
// Run: node tools/check-ky.mjs (exits with an error and the list of missing keys)
import { readFileSync, writeFileSync, mkdtempSync } from 'node:fs';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { pathToFileURL } from 'node:url';

const src = readFileSync(new URL('../i18n.js', import.meta.url), 'utf8').replace(/^import .*$/m, 'const CHAPTERS = [], RULES = {};') + '\nexport { S };';
const tmp = join(mkdtempSync(join(tmpdir(), 'numo-ky-')), 'i18n.mjs');
writeFileSync(tmp, src);
const { S } = await import(pathToFileURL(tmp));
const miss = [];
const walk = (a, b, p) => {
  for (const k of Object.keys(a)) {
    const q = p ? `${p}.${k}` : k;
    if (!b || !(k in b)) miss.push(q);
    else if (typeof a[k] === 'object' && a[k] !== null) {
      if (Array.isArray(a[k]) && a[k].length !== b[k].length) miss.push(`${q} (length)`);
      walk(a[k], b[k], q);
    } else if (typeof a[k] !== typeof b[k]) miss.push(`${q} (type)`);
  }
};
walk(S.ru, S.ky, '');
if (miss.length) { console.error('No Kyrgyz text for:', miss.join(', ')); process.exit(1); }
console.log('Kyrgyz: every text is there');

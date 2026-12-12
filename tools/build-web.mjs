// Copies the game into www/ — the folder the Android and iOS apps are built from.
import fs from 'node:fs';
const FILES = ['index.html', 'style.css', 'ui.js', 'logic.js', 'tools/bot.mjs', 'manifest.webmanifest', 'sw.js', 'privacy.html', 'icons', 'fonts'];
fs.rmSync('www', { recursive: true, force: true });
for (const f of FILES) fs.cpSync(f, `www/${f}`, { recursive: true });
console.log('www/ ready');

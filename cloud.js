// Accounts, the cloud copy of the progress and the weekly league, through Supabase (REST, public key only).
// Tables and their row rules are in supabase/accounts.sql. The Flutter app (app/lib/cloud.dart) does the same.

const API = 'https://fjlcgcxkbuggcvltvgcn.supabase.co';
const KEY = 'sb_publishable_p96mfNW9ZhmDIvI-o-AnUQ_uJuk_hom';     // public key: row level security guards the tables
// the confirmation and password e-mails link here; Supabase → Authentication → URL Configuration → Redirect URLs must list it
export const SITE_URL = 'https://summa-ten.vercel.app/';
const AUTH_KEY = 'summa.auth';

let auth = (() => { try { return JSON.parse(localStorage.getItem(AUTH_KEY) || 'null'); } catch { return null; } })();
const keep = () => { try { if (auth) localStorage.setItem(AUTH_KEY, JSON.stringify(auth)); else localStorage.removeItem(AUTH_KEY); } catch { /* private mode */ } };
export const signedIn = () => !!auth?.refresh;
export const email = () => auth?.email || '';
export const userId = () => auth?.id || '';

// an error the page can show: its code is a key in i18n.js (cloudErr.*)
export class CloudError extends Error {}

const head = (withAuth = false, extra = {}) => ({
  apikey: KEY, 'Content-Type': 'application/json',
  ...(withAuth && auth?.access ? { Authorization: `Bearer ${auth.access}` } : {}),
  ...extra,
});
async function call(path, { method = 'GET', body, withAuth = false, extra } = {}) {
  let r;
  try {
    r = await fetch(API + path, { method, headers: head(withAuth, extra), body: body === undefined ? undefined : JSON.stringify(body), signal: AbortSignal.timeout?.(15000) });
  } catch { throw new CloudError('offline'); }
  const text = await r.text();
  let data = null;
  try { data = text ? JSON.parse(text) : null; } catch { /* not JSON */ }
  return { ok: r.ok, status: r.status, data };
}
function authError(res) {
  const m = String(res.data?.msg || res.data?.error_description || res.data?.message || res.data?.error || '').toLowerCase();
  if (m.includes('invalid login')) return new CloudError('badLogin');
  if (m.includes('already registered') || m.includes('already exists')) return new CloudError('taken');
  if (m.includes('not confirmed')) return new CloudError('confirm');
  if (m.includes('password')) return new CloudError('weakPass');
  if (m.includes('email')) return new CloudError('badEmail');
  if (m.includes('rate') || res.status === 429) return new CloudError('tooMany');
  return new CloudError('fail');
}
function take(b) {
  auth = { access: b.access_token, refresh: b.refresh_token, exp: Date.now() + (b.expires_in || 3600) * 1000, id: b.user?.id || auth?.id || '', email: b.user?.email || auth?.email || '' };
  keep();
}

// ---------- signing in ----------
// true when signed in at once, false when the e-mail must be confirmed first
export async function signUp(mail, password, name) {
  const r = await call(`/auth/v1/signup?redirect_to=${encodeURIComponent(SITE_URL)}`, { method: 'POST', body: { email: mail, password, data: { name } } });
  if (!r.ok) throw authError(r);
  if (!r.data?.access_token) return false;
  take(r.data);
  return true;
}
export async function signIn(mail, password) {
  const r = await call('/auth/v1/token?grant_type=password', { method: 'POST', body: { email: mail, password } });
  if (!r.ok) throw authError(r);
  take(r.data);
}
export async function signOut() {
  try { await call('/auth/v1/logout', { method: 'POST', withAuth: true }); } catch { /* signed out here anyway */ }
  auth = null; keep();
}
export async function recover(mail) {
  const r = await call(`/auth/v1/recover?redirect_to=${encodeURIComponent(SITE_URL)}`, { method: 'POST', body: { email: mail } });
  if (!r.ok) throw authError(r);
}
export async function setPassword(password) {
  if (!await fresh()) throw new CloudError('fail');
  const r = await call('/auth/v1/user', { method: 'PUT', withAuth: true, body: { password } });
  if (!r.ok) throw authError(r);
}

// The links in the e-mails open the site with the session in the address (#access_token=…).
// Returns null when there is none, 'in' or 'recovery' when signed in, or an error code.
export async function fromLink() {
  const hash = location.hash.slice(1);
  if (!hash.includes('access_token=') && !hash.includes('error')) return null;
  history.replaceState(null, '', location.pathname + location.search);
  const q = Object.fromEntries(new URLSearchParams(hash));
  if (!q.access_token) return 'linkBad';
  auth = { access: q.access_token, refresh: q.refresh_token, exp: Date.now() + (+q.expires_in || 3600) * 1000, id: '', email: '' };
  const r = await call('/auth/v1/user', { withAuth: true });
  if (!r.ok) { auth = null; keep(); return 'linkBad'; }
  auth.id = r.data.id; auth.email = r.data.email; keep();
  return q.type === 'recovery' ? 'recovery' : 'in';
}

// a valid access token, refreshed when it is about to run out
async function fresh() {
  if (!signedIn()) return false;
  if (Date.now() < auth.exp - 60000) return true;
  const r = await call('/auth/v1/token?grant_type=refresh_token', { method: 'POST', body: { refresh_token: auth.refresh } });
  if (r.status >= 400 && r.status < 500) { auth = null; keep(); return false; }   // the session ended (e.g. the password changed)
  if (!r.ok) return false;
  take(r.data);
  return true;
}

// ---------- the weekly league ----------
// the Monday of this week in Bishkek time, as 2026-12-14
export function weekStart(now = Date.now()) {
  const d = new Date(now + 6 * 3600e3), day = (d.getUTCDay() + 6) % 7;
  return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate() - day)).toISOString().slice(0, 10);
}
export async function league(tier, week = weekStart()) {
  const r = await call(`/rest/v1/numo_league?select=id,name,pts&tier=eq.${tier}&week=eq.${week}&pts=gt.0&order=pts.desc&limit=30`);
  if (!r.ok) throw new CloudError('offline');
  return r.data;
}
export async function myTier() {
  if (!signedIn() || !userId()) return 0;
  const r = await call(`/rest/v1/numo_league?select=tier&id=eq.${userId()}`);
  return r.ok && r.data?.[0] ? r.data[0].tier : 0;
}

// ---------- the progress copy ----------
export async function pull() {
  if (!await fresh()) return null;
  const r = await call(`/rest/v1/numo_progress?select=data&id=eq.${auth.id}`, { withAuth: true });
  if (!r.ok) throw new CloudError('offline');
  return r.data?.[0]?.data || null;
}
export async function push(data, row) {
  if (!await fresh()) return false;
  const up = { Prefer: 'resolution=merge-duplicates,return=minimal' };
  const p = await call('/rest/v1/numo_progress', { method: 'POST', withAuth: true, extra: up, body: { id: auth.id, data, updated_at: new Date().toISOString() } });
  if (!p.ok) throw new CloudError('fail');
  if (row) {
    const l = await call('/rest/v1/numo_league', { method: 'POST', withAuth: true, extra: up, body: { id: auth.id, ...row } });
    if (!l.ok) throw new CloudError('fail');
  }
  return true;
}

// Joins two copies of the save (this device's and the cloud's). Nothing earned is lost: stars, records, achievements
// and counters take the larger value; coins, boosters and tile colours come from the copy changed last;
// sound, theme and language stay as they are on this device. The Flutter app merges the same way.
export function mergeSave(a, b) {
  const newer = (b.at || 0) > (a.at || 0) ? b : a;
  const maxMap = (x = {}, y = {}) => { const o = { ...x }; for (const [k, v] of Object.entries(y)) o[k] = Math.max(o[k] || 0, v); return o; };
  const out = { ...a };
  for (const k of ['stars', 'best', 'daily', 'stats']) out[k] = maxMap(a[k], b[k]);
  out.seen = { ...(b.seen || {}), ...(a.seen || {}) };
  out.ach = { ...(b.ach || {}), ...(a.ach || {}) };
  for (const k of ['marathon', 'endless', 'endlessChains']) out[k] = Math.max(a[k] || 0, b[k] || 0);
  const sa = a.streak || {}, sb = b.streak || {};
  out.streak = { ...((sb.last || '') > (sa.last || '') ? sb : sa), best: Math.max(sa.best || 0, sb.best || 0) };
  for (const k of ['coins', 'bonusHints', 'bonusHammers', 'skin', 'name', 'tutorial']) if (newer[k] !== undefined) out[k] = newer[k];
  out.skins = [...new Set([...(a.skins || []), ...(b.skins || [])])];
  const ma = a.missions || {}, mb = b.missions || {};
  out.missions = ma.day === mb.day
    ? { day: ma.day, have: (ma.have || [0, 0, 0]).map((v, i) => Math.max(v, mb.have?.[i] || 0)), claimed: !!(ma.claimed || mb.claimed) }
    : (mb.day || '') > (ma.day || '') ? mb : ma;
  out.week = (b.week || '') > (a.week || '') ? b.week : a.week;
  out.weekPts = Math.max(a.week === out.week ? a.weekPts || 0 : 0, b.week === out.week ? b.weekPts || 0 : 0);
  out.at = Math.max(a.at || 0, b.at || 0);
  return out;
}

// Accounts, the cloud copy of the progress and the weekly league, through Supabase (REST, public key only).
// The same tables and rules as the web version (cloud.js, supabase/accounts.sql).
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'save.dart';

const _api = 'https://fjlcgcxkbuggcvltvgcn.supabase.co';
const _key = 'sb_publishable_p96mfNW9ZhmDIvI-o-AnUQ_uJuk_hom'; // public key: row level security guards the tables
// the confirmation and password e-mails open the site, which finishes signing in there
const _redirect = 'https://summa-ten.vercel.app/';
const _authKey = 'summa.auth';

// an error the screen can show: its code picks the text (cloudErrText in account.dart)
class CloudError implements Exception {
  final String code; // badLogin taken confirm weakPass badEmail tooMany offline fail
  const CloudError(this.code);
}

class _Auth {
  String access, refresh, id, email;
  int exp;
  _Auth(this.access, this.refresh, this.exp, this.id, this.email);
  Map<String, dynamic> toJson() => {'access': access, 'refresh': refresh, 'exp': exp, 'id': id, 'email': email};
  static _Auth? from(Object? j) => j is Map && j['refresh'] is String
      ? _Auth('${j['access'] ?? ''}', j['refresh'] as String, (j['exp'] as num?)?.toInt() ?? 0, '${j['id'] ?? ''}', '${j['email'] ?? ''}')
      : null;
}

class Cloud {
  _Auth? _auth;
  SharedPreferences? _prefs;
  DateTime? lastSync;
  bool _syncing = false;
  Timer? _timer;

  bool get signedIn => _auth != null;
  String get email => _auth?.email ?? '';
  String get userId => _auth?.id ?? '';

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final raw = _prefs!.getString(_authKey);
      if (raw != null) _auth = _Auth.from(jsonDecode(raw));
    } catch (_) {/* signed out */}
    Save.onStore = syncSoon;
  }

  void _keep() {
    final a = _auth;
    if (a == null) {
      _prefs?.remove(_authKey);
    } else {
      _prefs?.setString(_authKey, jsonEncode(a.toJson()));
    }
  }

  Future<(int, dynamic)> _call(String path, {String method = 'GET', Object? body, bool withAuth = false, Map<String, String>? extra}) async {
    final h = {'apikey': _key, 'Content-Type': 'application/json', if (withAuth && _auth != null) 'Authorization': 'Bearer ${_auth!.access}', ...?extra};
    http.Response r;
    try {
      final req = http.Request(method, Uri.parse(_api + path))..headers.addAll(h);
      if (body != null) req.body = jsonEncode(body);
      r = await http.Response.fromStream(await http.Client().send(req).timeout(const Duration(seconds: 15)));
    } catch (_) {
      throw const CloudError('offline');
    }
    dynamic data;
    try {
      data = r.body.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {/* not JSON */}
    return (r.statusCode, data);
  }

  static bool _ok(int s) => s >= 200 && s < 300;

  CloudError _authError(int status, dynamic d) {
    final m = (d is Map ? '${d['msg'] ?? d['error_description'] ?? d['message'] ?? d['error'] ?? ''}' : '').toLowerCase();
    if (m.contains('invalid login')) return const CloudError('badLogin');
    if (m.contains('already registered') || m.contains('already exists')) return const CloudError('taken');
    if (m.contains('not confirmed')) return const CloudError('confirm');
    if (m.contains('password')) return const CloudError('weakPass');
    if (m.contains('email')) return const CloudError('badEmail');
    if (m.contains('rate') || status == 429) return const CloudError('tooMany');
    return const CloudError('fail');
  }

  void _take(Map b) {
    final user = b['user'] as Map?;
    _auth = _Auth('${b['access_token']}', '${b['refresh_token']}', DateTime.now().millisecondsSinceEpoch + ((b['expires_in'] as num?)?.toInt() ?? 3600) * 1000,
        '${user?['id'] ?? _auth?.id ?? ''}', '${user?['email'] ?? _auth?.email ?? ''}');
    _keep();
  }

  // ---------- signing in ----------
  // true when signed in at once, false when the e-mail must be confirmed first
  Future<bool> signUp(String mail, String password, String name) async {
    final (s, d) = await _call('/auth/v1/signup?redirect_to=${Uri.encodeComponent(_redirect)}', method: 'POST', body: {'email': mail, 'password': password, 'data': {'name': name}});
    if (!_ok(s)) throw _authError(s, d);
    if (d is! Map || d['access_token'] == null) return false;
    _take(d);
    return true;
  }

  Future<void> signIn(String mail, String password) async {
    final (s, d) = await _call('/auth/v1/token?grant_type=password', method: 'POST', body: {'email': mail, 'password': password});
    if (!_ok(s) || d is! Map) throw _authError(s, d);
    _take(d);
  }

  Future<void> signOut() async {
    try {
      await _call('/auth/v1/logout', method: 'POST', withAuth: true);
    } catch (_) {/* signed out here anyway */}
    _auth = null;
    _keep();
  }

  Future<void> recover(String mail) async {
    final (s, d) = await _call('/auth/v1/recover?redirect_to=${Uri.encodeComponent(_redirect)}', method: 'POST', body: {'email': mail});
    if (!_ok(s)) throw _authError(s, d);
  }

  // a valid access token, refreshed when it is about to run out
  Future<bool> _fresh() async {
    final a = _auth;
    if (a == null) return false;
    if (DateTime.now().millisecondsSinceEpoch < a.exp - 60000) return true;
    final (s, d) = await _call('/auth/v1/token?grant_type=refresh_token', method: 'POST', body: {'refresh_token': a.refresh});
    if (s >= 400 && s < 500) {
      _auth = null; // the session ended (e.g. the password changed)
      _keep();
      return false;
    }
    if (!_ok(s) || d is! Map) return false;
    _take(d);
    return true;
  }

  // ---------- the weekly league ----------
  Future<List<(String, String, int)>> league(int tier, [String? week]) async {
    final (s, d) = await _call('/rest/v1/numo_league?select=id,name,pts&tier=eq.$tier&week=eq.${week ?? weekStart()}&pts=gt.0&order=pts.desc&limit=30');
    if (!_ok(s) || d is! List) throw const CloudError('offline');
    return [for (final r in d) ('${r['id']}', '${r['name']}', (r['pts'] as num).toInt())];
  }

  Future<int> myTier() async {
    if (!signedIn || userId.isEmpty) return 0;
    final (s, d) = await _call('/rest/v1/numo_league?select=tier&id=eq.$userId');
    return _ok(s) && d is List && d.isNotEmpty ? (d[0]['tier'] as num).toInt() : 0;
  }

  // ---------- the progress copy ----------
  Future<Map<String, dynamic>?> pull() async {
    if (!await _fresh()) return null;
    final (s, d) = await _call('/rest/v1/numo_progress?select=data&id=eq.${_auth!.id}', withAuth: true);
    if (!_ok(s)) throw const CloudError('offline');
    return d is List && d.isNotEmpty && d[0]['data'] is Map ? Map<String, dynamic>.from(d[0]['data'] as Map) : null;
  }

  Future<bool> push(Map<String, dynamic> data, Map<String, dynamic>? row) async {
    if (!await _fresh()) return false;
    const up = {'Prefer': 'resolution=merge-duplicates,return=minimal'};
    final (s, _) = await _call('/rest/v1/numo_progress',
        method: 'POST', withAuth: true, extra: up, body: {'id': _auth!.id, 'data': data, 'updated_at': DateTime.now().toUtc().toIso8601String()});
    if (!_ok(s)) throw const CloudError('fail');
    if (row != null) {
      final (l, _) = await _call('/rest/v1/numo_league', method: 'POST', withAuth: true, extra: up, body: {'id': _auth!.id, ...row});
      if (!_ok(l)) throw const CloudError('fail');
    }
    return true;
  }

  // ---------- keeping the copy up to date ----------
  String get leagueName {
    var n = save.name.isNotEmpty ? save.name : email.split('@').first;
    if (n.isEmpty) n = 'Numo';
    if (n.length > 16) n = n.substring(0, 16);
    return n.padRight(2, '.');
  }

  void syncSoon() {
    if (!signedIn) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 4), () => sync().catchError((_) {/* tried again after the next change */}));
  }

  // pullFirst: join the cloud copy into this device's save before sending it
  Future<void> sync({bool pullFirst = false}) async {
    if (!signedIn || _syncing) return;
    _syncing = true;
    try {
      if (pullFirst) {
        final remote = await pull();
        if (remote != null) {
          save.fromJson(mergeSave(save.toJson(), remote));
          save.write();
        }
      }
      if (save.week != weekStart()) {
        save.week = weekStart();
        save.weekPts = 0;
      }
      await push(save.toJson(), {'name': leagueName, 'week': save.week, 'pts': save.weekPts});
      lastSync = DateTime.now();
    } finally {
      _syncing = false;
    }
  }

  // sends the last changes at once (the app goes to the background)
  void flush() {
    if (!signedIn || _timer?.isActive != true) return;
    _timer!.cancel();
    sync().catchError((_) {/* next time */});
  }
}

final cloud = Cloud();

// Joins two copies of the save (this device's and the cloud's) exactly like mergeSave in cloud.js. Nothing earned is
// lost: stars, records, achievements and counters take the larger value; coins, boosters and tile colours come from
// the copy changed last; sound, theme and language stay as they are on this device.
Map<String, dynamic> mergeSave(Map<String, dynamic> a, Map<String, dynamic> b) {
  num n(Object? v) => v is num ? v : 0;
  String s(Object? v) => v is String ? v : '';
  Map<String, dynamic> m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  final newer = n(b['at']) > n(a['at']) ? b : a;
  Map<String, dynamic> maxMap(Object? x, Object? y) {
    final o = m(x);
    m(y).forEach((k, v) => o[k] = math.max(n(o[k]), n(v)));
    return o;
  }

  final out = Map<String, dynamic>.from(a);
  for (final k in ['stars', 'best', 'daily', 'stats']) {
    out[k] = maxMap(a[k], b[k]);
  }
  out['seen'] = {...m(b['seen']), ...m(a['seen'])};
  out['ach'] = {...m(b['ach']), ...m(a['ach'])};
  for (final k in ['marathon', 'endless', 'endlessChains']) {
    out[k] = math.max(n(a[k]), n(b[k]));
  }
  final sa = m(a['streak']), sb = m(b['streak']);
  out['streak'] = {...(s(sb['last']).compareTo(s(sa['last'])) > 0 ? sb : sa), 'best': math.max(n(sa['best']), n(sb['best']))};
  for (final k in ['coins', 'bonusHints', 'bonusHammers', 'skin', 'name', 'tutorial']) {
    if (newer[k] != null) out[k] = newer[k];
  }
  out['skins'] = <dynamic>{...(a['skins'] as List? ?? const []), ...(b['skins'] as List? ?? const [])}.toList();
  final ma = m(a['missions']), mb = m(b['missions']);
  if (ma['day'] == mb['day']) {
    final ha = (ma['have'] as List?) ?? const [0, 0, 0], hb = (mb['have'] as List?) ?? const [];
    out['missions'] = {
      'day': ma['day'],
      'have': [for (var i = 0; i < ha.length; i++) math.max(n(ha[i]), i < hb.length ? n(hb[i]) : 0)],
      'claimed': ma['claimed'] == true || mb['claimed'] == true,
    };
  } else {
    out['missions'] = s(mb['day']).compareTo(s(ma['day'])) > 0 ? mb : ma;
  }
  out['week'] = s(b['week']).compareTo(s(a['week'])) > 0 ? b['week'] : a['week'];
  out['weekPts'] = math.max(a['week'] == out['week'] ? n(a['weekPts']) : 0, b['week'] == out['week'] ? n(b['weekPts']) : 0);
  out['at'] = math.max(n(a['at']), n(b['at']));
  return out;
}

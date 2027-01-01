import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import 'core.dart';

class Store {
  late Database db;
  RowData data = empty(), session = {};
  final vault = const FlutterSecureStorage();
  String state = 'Solo locale';
  bool busy = false;
  Future<void> eraseLocal() async {
    if (busy || session['refresh_token'] != null)
      throw Exception('Disconnetti prima il cloud');
    await vault.delete(key: 'percorsi.session');
    await vault.delete(key: 'percorsi.pin');
    db.execute('DELETE FROM kv');
    db.execute('VACUUM');
    data = empty();
    remote = null;
    state = 'Solo locale';
  }

  Future<void> eraseRemote() async {
    if (busy) throw Exception('Sincronizzazione in corso');
    await token();
    busy = true;
    try {
      final id = session['user']['id'];
      await api('/rest/v1/percorsi?owner=eq.$id', method: 'DELETE');
      await logout();
    } finally {
      busy = false;
    }
  }

  bool editing = false;
  String? remote;
  int rev = 0;
  Future<void> open() async {
    final dir = await getApplicationSupportDirectory();
    db = sqlite3.open('${dir.path}/registro.sqlite');
    db.execute(
      'CREATE TABLE IF NOT EXISTS kv(k TEXT PRIMARY KEY, v TEXT NOT NULL)',
    );
    db.execute('PRAGMA secure_delete=ON');
    if (get('data') != '') {
      data = restore(get('data'));
    }
    try {
      session = jsonDecode(await vault.read(key: 'percorsi.session') ?? '{}');
    } catch (_) {
      state = 'Accesso da ripetere';
    }
  }

  String get(String k) =>
      db.select('SELECT v FROM kv WHERE k=?', [k]).firstOrNull?['v']
          as String? ??
      '';
  void put(String k, String v) =>
      db.execute('INSERT OR REPLACE INTO kv VALUES (?,?)', [k, v]);
  List<String> get copies => db
      .select("SELECT k FROM kv WHERE k LIKE 'copy-%' ORDER BY k DESC")
      .map((r) => r['k'] as String)
      .toList();
  void snapshot() {
    put('copy-${DateTime.now().toIso8601String()}', backup(data));
    for (final k in copies.skip(12)) {
      db.execute('DELETE FROM kv WHERE k=?', [k]);
    }
  }

  void save(RowData next, {bool cloud = false, bool force = false}) {
    db.execute('BEGIN IMMEDIATE');
    try {
      if (force || get('day') != today()) {
        snapshot();
        put('day', today());
      }
      put('data', backup(next));
      put('dirty', cloud ? '0' : '1');
      if (cloud) put('rev', '$rev');
      db.execute('COMMIT');
      data = next;
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  Future<dynamic> api(
    String path, {
    Object? body,
    String? method,
    bool auth = true,
  }) async {
    final req = http.Request(
      method ?? (body == null ? 'GET' : 'POST'),
      Uri.parse('${session['url']}$path'),
    );
    req.headers.addAll({
      'apikey': session['key'],
      'Content-Type': 'application/json',
      'Prefer': 'return=representation',
      if (auth) 'Authorization': 'Bearer ${session['access_token']}',
    });
    if (body != null) req.body = jsonEncode(body);
    final r = await http.Response.fromStream(
      await req.send().timeout(const Duration(seconds: 25)),
    );
    if (r.statusCode >= 300)
      throw Exception('Richiesta rifiutata (${r.statusCode})');
    return r.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<void> login(
    String url,
    String key,
    String email,
    String password,
    String action,
  ) async {
    if (!RegExp(r'^https://[a-z0-9-]+\.supabase\.co$').hasMatch(url) ||
        !(key.startsWith('sb_publishable_') || key.startsWith('eyJ')))
      throw Exception('Controlla URL e chiave pubblicabile');
    if (key.startsWith('eyJ') &&
        jsonDecode(
              utf8.decode(
                base64Url.decode(base64Url.normalize(key.split('.')[1])),
              ),
            )['role'] !=
            'anon')
      throw Exception('Usa solo chiavi anon');
    session = {'url': url, 'key': key};
    final r = await api(
      '/auth/v1/$action',
      auth: false,
      body: {'email': email, if (action != 'recover') 'password': password},
    );
    if (action.startsWith('token')) {
      await accept(r);
    } else {
      session = {};
    }
  }

  Future<void> accept(RowData r) async {
    final owner = "${session['url']}/${r['user']['id']}";
    if (get('owner') != '' && get('owner') != owner)
      throw Exception('Archivio già associato a un altro account');
    put('owner', owner);
    session.addAll(r);
    await vault.write(key: 'percorsi.session', value: jsonEncode(session));
  }

  Future<void> token() async {
    if (session['refresh_token'] == null) throw Exception('Accedi a Supabase');
    if ((session['expires_at'] ?? 0) <
        DateTime.now().millisecondsSinceEpoch ~/ 1000 + 120) {
      await accept(
        await api(
          '/auth/v1/token?grant_type=refresh_token',
          body: {'refresh_token': session['refresh_token']},
          auth: false,
        ),
      );
    }
  }

  Future<void> logout() async {
    try {
      await api('/auth/v1/logout?scope=global', body: {});
    } finally {
      session = {};
      remote = null;
      await vault.delete(key: 'percorsi.session');
      state = 'Solo locale';
    }
  }

  Future<void> sync() async {
    if (busy || session['refresh_token'] == null || remote != null) return;
    busy = true;
    state = 'Sincronizzazione…';
    try {
      await token();
      final user = session['user']['id'];
      const path = '/rest/v1/percorsi';
      final List result = await api('$path?owner=eq.$user&select=rev,payload');
      if (editing) return;
      final last = int.tryParse(get('rev')) ?? 0;
      rev = result.isEmpty ? 0 : result.first['rev'];
      final dirty = get('dirty') == '1';
      if (rev != last && result.isNotEmpty) {
        final String s = result.first['payload'];
        final other = restore(s);
        if (dirty && backup(data) != s) {
          remote = s;
          state = 'Conflitto • scegli in Backup';
          return;
        }
        save(other, cloud: true, force: true);
      } else if (dirty || result.isEmpty) {
        final s = backup(data);
        final List written = await api(
          rev == 0 ? path : '$path?owner=eq.$user&rev=eq.$rev',
          method: rev == 0 ? 'POST' : 'PATCH',
          body: {'owner': user, 'rev': rev + 1, 'payload': s},
        );
        if (written.isEmpty) throw Exception('Versione cambiata');
        put('rev', '${rev + 1}');
        if (backup(data) == s) put('dirty', '0');
      }
      state = get('dirty') == '1' ? 'Modifiche in attesa' : 'Sincronizzato';
    } catch (_) {
      state = 'Errore sync • nuovo tentativo tra 60 s';
    } finally {
      busy = false;
      put(
        'log',
        ([
          '${DateTime.now().toString().substring(0, 19)}  $state',
          ...get('log').split('\n'),
        ].take(20)).join('\n'),
      );
    }
  }

  void resolve(bool cloud) {
    final other = restore(remote!);
    if (cloud) {
      save(other, cloud: true, force: true);
    } else {
      put('copy-${DateTime.now().toIso8601String()}', remote!);
      put('rev', '$rev');
    }
    remote = null;
  }
}

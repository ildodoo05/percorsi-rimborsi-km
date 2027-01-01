import 'package:flutter_test/flutter_test.dart';
import 'package:percorsi/core.dart';
import 'package:percorsi/store.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:timezone/data/latest.dart' as tz;

class Server {
  RowData? row;
}

class Device extends Store {
  final Server server;
  bool offline = false;
  Device(this.server) {
    db = sqlite3.openInMemory();
    db.execute('CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)');
    session = {
      'refresh_token': 'mock',
      'user': {'id': 'synthetic'},
    };
  }
  @override
  Future<void> token() async {}
  @override
  Future<dynamic> api(
    String path, {
    Object? body,
    String? method,
    bool auth = true,
  }) async {
    if (offline) throw StateError('offline');
    if (method == 'PATCH' && !path.endsWith("rev=eq.${server.row!['rev']}"))
      return [];
    if (body != null) server.row = body as RowData;
    return [if (server.row != null) server.row!];
  }
}

void main() {
  tz.initializeTimeZones();
  test(
    'due dispositivi • disconnessione, rientro, conflitto e ripristino',
    () async {
      final server = Server(), pc = Device(server), phone = Device(server);
      await pc.sync();
      await phone.sync();
      phone.offline = true;
      phone.save({
        ...phone.data,
        'profile': {'person': 'A'},
      });
      await phone.sync();
      expect(phone.get('dirty'), '1');
      phone.offline = false;
      await phone.sync();
      await pc.sync();
      expect(pc.data['profile']['person'], 'A');
      pc.save({
        ...pc.data,
        'profile': {'person': 'B'},
      });
      phone.save({
        ...phone.data,
        'profile': {'person': 'C'},
      });
      await pc.sync();
      await phone.sync();
      expect(phone.remote, isNotNull);
      expect(phone.data['profile']['person'], 'C');
      phone.resolve(true);
      expect(phone.data['profile']['person'], 'B');
      expect(
        phone.copies.any(
          (k) => restore(phone.get(k))['profile']['person'] == 'C',
        ),
        isTrue,
      );
    },
  );
  test('integrità foto, spese e saldo', () {
    final m = empty();
    final t = <String, dynamic>{
      'id': 't',
      'date': '2027-01-03',
      'status': states[2],
      'km': '100',
      'rate': '0,6578',
      'paid': '40',
      'expenses': [
        {
          'cat': 'Pedaggi',
          'amount': '4,22',
          'files': [
            {'bytes': 'AQID', 'name': 'test.jpg'},
          ],
        },
      ],
    };
    m['trips'].add(t);
    expect(total(t) - paid(t), 3000);
    expect(restore(backup(m)), m);
  });
}

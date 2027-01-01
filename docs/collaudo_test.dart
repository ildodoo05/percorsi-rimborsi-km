// Collaudo facoltativo su dati sintetici. Eseguire flutter test docs/collaudo_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:percorsi/core.dart';
import 'package:percorsi/main.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  tz.initializeTimeZones();
  testWidgets('Nota definitiva, blocco duplicato, rettifica e riemissione', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    store.db = sqlite3.openInMemory();
    store.db.execute('CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)');
    store.data = empty();
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();
    final h = tester.state<Hub>(find.byType(Home));
    final t = <String, dynamic>{
      'id': 't',
      'from': 'Alfa',
      'to': 'Beta',
      'ret': true,
      'km': '60',
      'back': '40',
      'date': today(),
      'vehicle': 'a',
      'plate': 'TEST',
      'car': 'Test',
      'rate': '0,6578',
      'status': states[1],
      'reason': 'Rilievo',
      'expenses': <dynamic>[],
    };
    h.put('trips', t);
    h.go(9);
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      final f = find.text(text).first;
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap('Emetti nota definitiva');
    await tap('Conferma');
    expect(h.list('notes').length, 1);
    final id = h.list('notes').first['id'];
    expect(h.list('trips').first['note'], id);
    await tap('Emetti nota definitiva');
    expect(h.list('notes').length, 1);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap('Rettifica');
    await tap('Conferma');
    expect(h.list('trips').first['note'], isNull);
    h.put('trips', {...t, 'km': '80'});
    await tester.pumpAndSettle();
    await tap('Emetti nota definitiva');
    await tap('Conferma');
    final notes = h.list('notes');
    expect(notes.length, 2);
    expect(notes.first['void'], true);
    expect(notes.last['id'], isNot(id));
    expect(mileage(notes.first['trips'].first), 6578);
    expect(mileage(notes.last['trips'].first), 7894);
    await tester.pumpWidget(const SizedBox());
  });
}

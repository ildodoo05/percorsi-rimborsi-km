import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:sqlite3/sqlite3.dart';
import 'package:percorsi/core.dart';
import 'package:percorsi/main.dart';
import 'package:percorsi/reports.dart';
import 'package:percorsi/tax.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  final t = <String, dynamic>{
    'id': '1',
    'date': '2027-01-01',
    'from': 'Alfa',
    'to': 'Beta',
    'via': 'Gamma | Delta',
    'ret': true,
    'km': '60',
    'back': '40',
    'rate': '0,6578',
    'reason': 'Riunione',
    'status': states[1],
    'plate': 'TEST',
    'car': 'Auto',
  };
  test('metri e centesimi', () {
    for (final e in {
      100: 6578,
      200: 13156,
      1000: 65780,
      12000: 789360,
    }.entries) {
      expect(mileage({'km': e.key, 'rate': '0,6578'}), e.value);
    }
    expect(mileage(t), 6578);
    expect(route(t), contains('Gamma'));
    expect(mileage({'km': '1', 'rate': '0.0050'}), 1);
    expect(validAmount('0,6578', 4), true);
    expect(validAmount('0,65789', 4), false);
    expect(dateOk('2028-02-29'), true);
    expect(dateOk('2027-02-29'), false);
  });
  test('backup HTML A/R, integrità e ZIP', () {
    final m = restore(
      jsonEncode({
        'person': 'Test',
        'studio': 'Studio',
        'car': 'Auto',
        'plate': 'TEST',
        'start': 'Alfa',
        'rate': 0.5,
        'trips': [
          {...t, 'km': 50, 'rate': 0.6578, 'paid': true, 'notes': ''},
        ],
      }),
    );
    expect(paid(m['trips'][0]), 6578);
    expect(restore(readBackup(zip(m, full: true), true)), m);
    expect(
      () => restore(backup(m).replaceAll('Alfa', 'Gamma')),
      throwsFormatException,
    );
  });
  test('ipotesi di confronto', () {
    for (final q in [50, 100]) {
      final r = simulate({
        'Quota fiscale %': q,
        'Rimborsi deducibili %': 100,
        'Rimborsi imponibili %': 0,
      });
      expect(r['Risparmio annuo'], closeTo(q == 100 ? 1738.32 : 553.16, .02));
      expect(r['Saldo 3 anni']!.round(), q == 100 ? 2947 : -348);
      expect(r['Saldo 5 anni']!.round(), q == 100 ? 6424 : 758);
    }
  });
  test('PDF multipagina e XLSX', () async {
    final n = {
      'profile': <String,dynamic>{},
      'period': 'Gennaio',
      'id': 'NS-TEST',
      'date': '2027-01-01',
      'trips': List.filled(90, t),
    };
    final b = await pdf(n);
    expect(b.length, greaterThan(5000));
    expect(decodeTable(excel(sheet(n)), true).length, 91);
    if (Platform.environment['SAMPLE'] == 'yes')
      File('../../work/test.pdf').writeAsBytesSync(b);
  });
  testWidgets('registro offline, apertura e salvataggio bozza', (tester) async {
    store.db = sqlite3.openInMemory();
    store.db.execute('CREATE TABLE kv(k TEXT PRIMARY KEY,v TEXT)');
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuova trasferta').last);
    await tester.pumpAndSettle();
    expect(find.text('Destinazione'), findsOneWidget);
    await tester.ensureVisible(find.text('Da rimborsare').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Da rimborsare').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bozza').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(restore(store.get('data'))['trips'].length, 1);
    await tester.pumpWidget(const SizedBox());
  });
}


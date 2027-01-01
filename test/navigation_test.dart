import 'dart:io';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:percorsi/main.dart';
import 'package:percorsi/core.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  tz.initializeTimeZones();
  for (final wide in [false, true]) {
    testWidgets('Pagine e percorsi • ${wide ? "desktop" : "mobile"}', (
      tester,
    ) async {
      tester.view.physicalSize = wide
          ? const Size(1280, 920)
          : const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      store.db = sqlite3.openInMemory();
      store.db.execute('CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)');
      store.data = empty();
      final y = today().substring(0, 4);
      store.data['cars'].add({'id': 'a', 'car': 'Auto test', 'plate': 'TEST'});
      for (final year in [y, '${int.parse(y) - 1}']) {
        store.data['rates'].add({
          'id': year,
          'year': year,
          'vehicle': 'a',
          'rate': year == y ? '0,6578' : '0,6266',
        });
      }
      store.data['profile']['start'] = 'Alfa';
      if (Platform.environment['SAMPLE'] == 'yes') {
        await tester.runAsync(() async {
          for (final f in ['Roboto', 'Ahem', 'MaterialIcons']) {
            final loader = FontLoader(f)
              ..addFont(
                rootBundle.load(
                  f == 'MaterialIcons'
                      ? 'fonts/MaterialIcons-Regular.otf'
                      : 'assets/regular.ttf',
                ),
              );
            await loader.load();
          }
        });
      }
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: const App()));
      await tester.pumpAndSettle();
      final h = tester.state<Hub>(find.byType(Home));
      final trip = <String, dynamic>{
        'id': 't',
        'from': 'Alfa',
        'to': 'Beta',
        'ret': true,
        'km': '60',
        'back': '40',
        'date': today(),
        'vehicle': 'a',
        'status': states[1],
        'reason': 'Rilievo',
        'expenses': <dynamic>[],
      };
      h.rateFor(trip);
      expect(mileage(trip), 6578);
      final older = clone(trip)..['date'] = '${int.parse(y) - 1}-01-01';
      h.rateFor(older);
      expect(mileage(older), 6266);
      h.put('trips', trip);
      await tester.pumpAndSettle();
      if (Platform.environment['SAMPLE'] == 'yes') {
        await tester.runAsync(() async {
          final b =
              key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final image = await b.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '../../work/ui-$wide.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
      for (final i in [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 2, 0]) {
        h.go(i);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: pages[i]);
      }
      h.put('trips', {...trip, 'km': '70'});
      expect(h.actual.length, 1);
      expect(h.list('history').length, 1);
      h.put('trips', {...trip, 'trash': true});
      expect(h.actual, isEmpty);
      h.put('trips', trip);
      expect(h.actual.length, 1);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

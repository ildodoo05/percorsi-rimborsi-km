import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as p;
import 'package:excel/excel.dart' as x;
import 'package:archive/archive.dart';
import 'core.dart';

Future<void> saveFile(String name, Uint8List bytes) async {
  final path = await FilePicker.platform.saveFile(
    fileName: name.split(RegExp(r'[/\\]')).last,
    bytes: bytes,
  );
  if (path != null && Platform.isWindows)
    await File(path).writeAsBytes(bytes, flush: true);
}

List<List<dynamic>> sheet(RowData n) => [
  [
    'Data',
    'Partenza',
    'Tappe',
    'Destinazione',
    'A/R',
    'Cliente',
    'Cantiere',
    'Progetto',
    'Commessa',
    'Motivo',
    'Auto',
    'Targa',
    'Km',
    '€/km',
    'Chilometrico',
    'Pedaggi',
    'Parcheggi',
    'Altro',
    'Totale',
    'Ricevuto',
    'Residuo',
    'Stato',
    'Note',
  ],
  for (final t in rows(n, 'trips'))
    [
      it(t['date']),
      t['from'],
      t['via'],
      t['to'],
      t['ret'] == true ? 'Sì' : 'No',
      for (final k in [
        'client',
        'site',
        'project',
        'code',
        'reason',
        'car',
        'plate',
      ])
        t[k],
      meters(t) / 1000,
      val(t['rate']),
      mileage(t) / 100,
      extra(t, 'Pedaggi') / 100,
      extra(t, 'Parcheggi') / 100,
      (extra(t) - extra(t, 'Pedaggi') - extra(t, 'Parcheggi')) / 100,
      total(t) / 100,
      paid(t) / 100,
      (total(t) - paid(t)) / 100,
      t['status'],
      t['notes'],
    ],
];
Uint8List excel(List<List<dynamic>> lines) {
  final book = x.Excel.createExcel();
  final tab = book['Sheet1'];
  for (final l in lines) {
    tab.appendRow([
      for (final v in l)
        v is num
            ? x.DoubleCellValue(v.toDouble())
            : x.TextCellValue('${v ?? ""}'),
    ]);
  }
  for (int i = 0; i < lines.first.length; i++) {
    tab.setColumnWidth(i, 23);
  }
  return Uint8List.fromList(book.encode()!);
}

Uint8List csv(List<List<dynamic>> lines) => Uint8List.fromList(
  utf8.encode(
    '\ufeff' +
        lines
            .map(
              (l) => l
                  .map((v) {
                    var s = v is num ? '$v'.replaceAll('.', ',') : '${v ?? ""}';
                    if (v is! num && RegExp(r'^\s*[=+@-]').hasMatch(s))
                      s = "'$s";
                    return '"${s.replaceAll('"', '""')}"';
                  })
                  .join(';'),
            )
            .join('\r\n'),
  ),
);
List<List<String>> decodeTable(Uint8List bytes, bool xlsx) {
  if (xlsx)
    return x.Excel.decodeBytes(bytes).tables.values.first.rows
        .map((r) => r.map((v) => v?.value.toString() ?? '').toList())
        .toList();
  final s = utf8.decode(bytes).replaceAll('\r', '');
  final a = <List<String>>[];
  var row = <String>[];
  var cell = '';
  var q = false;
  for (int i = 0; i < s.length; i++) {
    final c = s[i];
    if (c == '"') {
      if (q && i + 1 < s.length && s[i + 1] == '"') {
        cell += c;
        i++;
      } else {
        q = !q;
      }
    } else if (!q && (c == ';' || c == '\n')) {
      row.add(cell);
      cell = '';
      if (c == '\n') {
        a.add(row);
        row = [];
      }
    } else {
      cell += c;
    }
  }
  if (cell != '' || row.isNotEmpty) a.add([...row, cell]);
  return a;
}

Uint8List zip(RowData n, {bool full = false}) {
  final a = Archive();
  int count = 0;
  void add(String name, List<int> b) =>
      a.addFile(ArchiveFile(name, b.length, b));
  if (full) add('Percorsi.json', utf8.encode(backup(n)));
  for (final t in [...rows(n, 'trips'), ...rows(n, 'rates')]) {
    for (final e in [t, ...rows(t, 'expenses')]) {
      for (final f in rows(e, 'files')) {
        add(
          '${++count}_${f["name"].toString().replaceAll(RegExp(r"[^a-zA-Z0-9._-]"), "_")}',
          base64Decode(f['bytes']),
        );
      }
    }
  }
  return Uint8List.fromList(ZipEncoder().encode(a)!);
}

Future<Uint8List> pdf(RowData n, {List<List<dynamic>>? simulation}) async {
  final font = p.Font.ttf(await rootBundle.load('assets/regular.ttf')),
      bold = p.Font.ttf(await rootBundle.load('assets/bold.ttf'));
  final doc = p.Document(
    theme: p.ThemeData.withFont(base: font, bold: bold),
  );
  final a = rows(n, 'trips'), pr = n['profile'] as RowData;
  const green = PdfColor.fromInt(0xff103f39);
  p.Widget text(String s, [double size = 10]) => p.Text(
    s,
    style: p.TextStyle(fontSize: size, color: green),
  );
  final lines =
      simulation?.map((row) => row.map((v) => '$v').toList()).toList() ??
      [
        [
          'Data / auto',
          'Percorso / incarico',
          'Km',
          '€/km',
          'Km €',
          'Ped.',
          'Parc.',
          'Altro',
          'Totale €',
        ],
        for (final t in a)
          [
            '${it(t["date"])}\n${t["car"]}\n${t["plate"]}',
            "${route(t).replaceAll('↔', '>').replaceAll('→', '>') + (t['ret'] == true ? ' (A/R)' : '')}\n${[t['client'], t['site'], t['project'], t['code'], t['reason']].where((s) => s != null && s != '').join(' • ')}",
            fmt(meters(t) / 1000, 3),
            fmt(val(t['rate']), 4),
            fmt(mileage(t) / 100),
            fmt(extra(t, 'Pedaggi') / 100),
            fmt(extra(t, 'Parcheggi') / 100),
            fmt((extra(t) - extra(t, 'Pedaggi') - extra(t, 'Parcheggi')) / 100),
            fmt(total(t) / 100),
          ],
      ];
  doc.addPage(
    p.MultiPage(
      maxPages: 500,
      pageFormat: PdfPageFormat.a4,
      margin: const p.EdgeInsets.all(30),
      header: (c) => p.Container(
        margin: const p.EdgeInsets.only(bottom: 14),
        child: p.Row(
          children: [
            if (rows(pr, 'files').isNotEmpty)
              p.Image(
                p.MemoryImage(base64Decode(pr['files'][0]['bytes'])),
                width: 42,
                height: 42,
              ),
            p.SizedBox(width: 8),
            p.Expanded(child: text(pr['studio'] ?? 'Percorsi', 15)),
            text('${n["id"]}  /  ${it(n["date"])}', 11),
          ],
        ),
      ),
      footer: (c) => p.Padding(
        padding: const p.EdgeInsets.only(top: 12),
        child: text(
          'PERCORSI     /     ${n["period"]}                                     ${c.pageNumber} di ${c.pagesCount}',
          9,
        ),
      ),
      build: (c) => [
        text(
          simulation == null
              ? 'Nota spese   /   ${n["period"]} ${n["void"] == true ? " • ANNULLATA" : ""}'
              : 'Convenienza fiscale • simulazione',
          19,
        ),
        p.SizedBox(height: 8),
        text(
          '${pr["address"] ?? ""}    P. IVA ${pr["vat"] ?? "—"}\n${pr["person"] ?? ""}    CF ${pr["cf"] ?? "—"}',
        ),
        p.SizedBox(height: 14),
        p.TableHelper.fromTextArray(
          data: lines,
          headerDecoration: const p.BoxDecoration(color: green),
          headerStyle: p.TextStyle(
            font: bold,
            fontSize: 8,
            color: PdfColors.white,
          ),
          cellStyle: const p.TextStyle(fontSize: 8),
          cellPadding: const p.EdgeInsets.all(4),
          border: null,
          oddRowDecoration: const p.BoxDecoration(color: PdfColors.grey100),
          cellAlignment: p.Alignment.centerRight,
          cellAlignments: {
            0: p.Alignment.centerLeft,
            1: p.Alignment.centerLeft,
          },
          columnWidths: simulation != null
              ? null
              : {
                  0: const p.FixedColumnWidth(78),
                  1: const p.FlexColumnWidth(3),
                  for (int i = 2; i < 9; i++) i: const p.FixedColumnWidth(44),
                },
        ),
        p.SizedBox(height: 18),
        if (simulation == null) ...[
          text(
            '${fmt(sum(a, meters) / 1000, 3)} km    •    Chilometrico ${euro(sum(a, mileage))}    •    Spese ${euro(sum(a, extra))}',
            11,
          ),
          text(
            'Totale ${euro(sum(a, total))}    /    Ricevuto ${euro(sum(a, paid))}    /    Saldo ${euro(sum(a, total) - sum(a, paid))}',
            13,
          ),
          for (final t in a)
            for (final e in rows(t, 'expenses'))
              text(
                '${it(e["date"])} • ${e["cat"]} • ${e["description"]} • ${euro(units(e["amount"], 2))}',
              ),
          p.Container(
            padding: const p.EdgeInsets.only(top: 38),
            child: text(
              'Firma associato ______________________             Approvazione studio ______________________',
            ),
          ),
        ] else
          text(
            'Ipotesi da verificare con il commercialista. Non costituisce consulenza fiscale.',
          ),
      ],
    ),
  );
  return doc.save();
}

String readBackup(Uint8List b, bool zipped) => utf8.decode(
  zipped
      ? ZipDecoder()
                .decodeBytes(b, verify: true)
                .findFile('Percorsi.json')!
                .content
            as List<int>
      : b,
);

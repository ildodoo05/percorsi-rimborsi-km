import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:timezone/timezone.dart' as tz;

typedef RowData = Map<String, dynamic>;
String uid() => const Uuid().v4();
String today() => tz.TZDateTime.now(
  tz.getLocation('Europe/Rome'),
).toString().substring(0, 10);
String it(String s) => s.split('-').reversed.join('/');
bool dateOk(String s) =>
    RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(s) &&
    DateTime.tryParse(s)?.toIso8601String().startsWith(s) == true;
String fmt(num n, [int d = 2]) => NumberFormat.decimalPatternDigits(
  locale: 'it_IT',
  decimalDigits: d,
).format(n);
String euro(num c) => '${fmt(c / 100)} €';
double val(dynamic x) => double.tryParse('$x'.replaceAll(',', '.')) ?? 0;
int units(dynamic x, int d) {
  final p = '$x'.replaceAll(',', '.').split('.');
  return (int.tryParse(p.first) ?? 0) * [1, 10, 100, 1000, 10000][d] +
      (int.tryParse(
            (p.length > 1 ? p.last : '').padRight(d, '0').substring(0, d),
          ) ??
          0);
}

bool validAmount(Object? x, int d) =>
    RegExp('^[0-9]{1,7}([.,][0-9]{1,$d})?\$').hasMatch('$x');
const states = [
  'Bozza',
  'Da rimborsare',
  'Presentata',
  'Rimborsata',
  'Annullata',
];
const reasons =
    'Sopralluogo,Riunione di cantiere,Direzione lavori,Incontro cliente,Riunione tecnica,Uffici comunali,Visita fornitori,Verifica lavori,Collaudo,Rilievo,Incontro con professionisti,Altro';
const categories = [
  'Pedaggi',
  'Parcheggi',
  'Traghetto',
  'Vitto',
  'Pernottamento',
  'Altre spese',
];
const tables = [
  'trips',
  'cars',
  'rates',
  'clients',
  'models',
  'notes',
  'meters',
  'history',
];
RowData empty() => {
  'version': 2,
  'profile': {
    'goal': '12000',
    'total': '15000',
    'share': '50',
    'reasons': reasons,
  },
  'tax': <String, dynamic>{},
  for (final k in tables) k: <dynamic>[],
};
List<RowData> rows(RowData m, String key) =>
    (m[key] as List? ?? []).cast<RowData>();
RowData clone(RowData m) => jsonDecode(jsonEncode(m));
int meters(RowData t) =>
    units(t['km'], 3) + (t['ret'] == true ? units(t['back'], 3) : 0);
int mileage(RowData t) => (meters(t) * units(t['rate'], 4) + 50000) ~/ 100000;
int extra(RowData t, [String? cat]) => rows(t, 'expenses')
    .where((e) => cat == null || e['cat'] == cat)
    .fold<int>(0, (n, e) => n + units(e['amount'], 2));
int total(RowData t) => mileage(t) + extra(t);
int paid(RowData t) => units(t['paid'], 2);
bool active(RowData t) =>
    t['trash'] != true && states.sublist(1, 4).contains(t['status']);
int sum(Iterable<RowData> l, int Function(RowData) f) =>
    l.fold<int>(0, (n, t) => n + f(t));
String route(RowData t) => [
  t['from'],
  if ((t['via'] ?? '') != '') t['via'],
  t['to'],
].join(t['ret'] == true ? ' ↔ ' : ' → ');
String fingerprint(RowData t) => [
  t['date'],
  t['from'],
  t['to'],
  t['plate'],
  meters(t),
  t['startTime'] ?? '',
].join('|').toLowerCase();
String digest(String s) => sha256.convert(utf8.encode(s)).toString();
String backup(RowData m) {
  final s = jsonEncode(m);
  return jsonEncode({'sha256': digest(s), 'archive': m});
}

RowData restore(String s) {
  RowData v = jsonDecode(s);
  if (v['archive'] != null) {
    if (digest(jsonEncode(v['archive'])) != v['sha256'])
      throw const FormatException('Integrità non valida');
    v = v['archive'];
    if (v['version'] != 2 || v['profile'] is! RowData || v['tax'] is! RowData)
      throw const FormatException();
    for (final k in tables) {
      if (v[k] is! List || rows(v, k).any((e) => e['id'] is! String))
        throw const FormatException();
    }
    for (final t in rows(v, 'trips')) {
      if (!dateOk(t['date']) || !states.contains(t['status']))
        throw const FormatException();
      total(t);
    }
    return v;
  }
  final m = empty();
  if (v['trips'] is! List ||
      v['rate'] is! num ||
      v['rate'] <= 0 ||
      ['person', 'studio', 'start', 'car', 'plate'].any((k) => v[k] is! String))
    throw const FormatException();
  for (final k in ['person', 'studio', 'start']) {
    m['profile'][k] = v[k];
  }
  final car = {'id': uid(), 'car': v['car'], 'plate': v['plate']};
  m['cars'].add(car);
  m['rates'].add({
    'id': uid(),
    'vehicle': car['id'],
    'year': '2027',
    'rate': v['rate'].toStringAsFixed(4),
    'source': 'Percorsi HTML',
  });
  for (final t in rows(v, 'trips')) {
    if (!dateOk(t['date']) ||
        t['km'] is! num ||
        t['km'] <= 0 ||
        t['km'] > 50000 ||
        t['rate'] is! num ||
        t['rate'] <= 0 ||
        t['rate'] > 100 ||
        t['ret'] is! bool ||
        t['paid'] is! bool ||
        [
          'car',
          'plate',
          'from',
          'to',
          'reason',
          'notes',
        ].any((k) => t[k] is! String))
      throw const FormatException();
    final km = ((t['km'] * 10).round() / 10).toStringAsFixed(1);
    final r = <String, dynamic>{
      ...t,
      'vehicle': car['id'],
      'id': uid(),
      'km': km,
      'back': t['ret'] ? km : '',
      'rate': ((t['rate'] * 10000).round() / 10000).toStringAsFixed(4),
      'status': states[t['paid'] ? 3 : 1],
      'method': 'Percorsi HTML',
    };
    r['paid'] = (t['paid'] ? total(r) / 100 : 0).toStringAsFixed(2);
    m['trips'].add(r);
  }
  return m;
}

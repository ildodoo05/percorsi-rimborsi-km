part of 'main.dart';

extension Views on Hub {
  List<RowData> get actual =>
      list('trips').where(active).toList()
        ..sort((a, b) => b['date'].compareTo(a['date']));
  List<RowData> dated(String prefix) =>
      actual.where((t) => t['date'].startsWith(prefix)).toList();
  String distance(Iterable<RowData> ts) =>
      '${fmt(sum(ts, meters) / 1000, 2)} km';
  Widget dashboard({bool stats = false}) {
    final a = dated(year),
        m = dated(ym),
        prev = dated(
          DateTime(month.year, month.month - 1).toString().substring(0, 7),
        ),
        last = dated('${month.year - 1}');
    final goal = val(profile['goal']), km = sum(a, meters) / 1000;
    final p = goal > 0 ? km / goal : 0.0;
    Widget chart(String name, int Function(RowData) f, int div) {
      final values = List.generate(
        12,
        (i) =>
            sum(
              a.where((t) => int.parse(t['date'].substring(5, 7)) == i + 1),
              f,
            ) /
            div,
      );
      final max = math.max(1, values.reduce(math.max));
      return box([
        title(name),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (int i = 0; i < 12; i++)
              Expanded(
                child: Tooltip(
                  message: '${months[i]} • ${fmt(values[i])}',
                  child: InkWell(
                    onTap: () {
                      month = DateTime(month.year, i + 1);
                      refresh();
                    },
                    child: Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 6,
                          ),
                          height: 4 + values[i] / max * 104,
                          decoration: BoxDecoration(
                            color: month.month == i + 1
                                ? const Color(0xff288474)
                                : const Color(0xffafd0bb),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        Text(months[i][0]),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ]);
    }

    return column([
      if (cars.isEmpty)
        box([
          title('Configura il tuo registro'),
          const Text(
            'Importa il profilo privato da Backup oppure inserisci i dati dello studio e del veicolo.',
          ),
          line([
            btn('Importa profilo', () => go(12), Icons.upload_file),
            btn('Profilo', () => go(13), Icons.person_outline),
          ]),
        ]),
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: pine,
        ),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'Roboto',
            color: Colors.white,
            fontSize: 15,
          ),
          child: column([
            Text(
              'TOTALE MESE   /   ${label.toUpperCase()}',
              style: const TextStyle(
                color: lime,
                fontSize: 12,
                letterSpacing: 1.2,
              ),
            ),
            Text(
              euro(sum(m, total)),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 35,
                letterSpacing: -1,
              ),
            ),
            Text(
              '${distance(m)}    •    ${m.length} ${m.length == 1 ? "trasferta" : "trasferte"}    •    ${euro(sum(m, total) - sum(m, paid))} da ricevere',
            ),
            LinearProgressIndicator(
              value: p.clamp(0, 1),
              minHeight: 7,
              borderRadius: BorderRadius.circular(8),
              backgroundColor: Colors.white24,
              color: lime,
            ),
            Text('${fmt(p * 100, 1)}% di ${fmt(goal, 0)} km annui'),
          ]),
        ),
      ),
      grid([
        for (final e in {
          'Oggi': distance(dated(today())),
          'Nell’anno': distance(a),
          'Totale anno': euro(sum(a, total)),
          'Ricevuto¹': euro(sum(m, paid)),
          'Pedaggi': euro(sum(m, (t) => extra(t, 'Pedaggi'))),
          'Parcheggi': euro(sum(m, (t) => extra(t, 'Parcheggi'))),
          'Altre spese': euro(
            sum(m, extra) -
                sum(m, (t) => extra(t, 'Pedaggi') + extra(t, 'Parcheggi')),
          ),
          'Da ricevere anno': euro(sum(a, total) - sum(a, paid)),
        }.entries)
          box([Text(e.key), title(e.value)]),
      ], width: 155),
      const Text(
        '¹ Pagamenti relativi alle trasferte del mese, anche se liquidati in altre date.',
        style: TextStyle(fontSize: 12),
      ),
      grid([
        chart('Chilometri • $year', meters, 1000),
        chart('Importi • €', total, 100),
      ], width: 370),
      reminders(),
      if (prev.isNotEmpty)
        pair(
          'Mese precedente',
          "${distance(prev)} • ${euro(sum(prev, total))}",
        ),
      if (last.isNotEmpty)
        pair(
          'Anno precedente',
          "${distance(last)} • ${euro(sum(last, total))}",
        ),
      if (stats) ...[
        box([
          title('Medie e previsione'),
          pair('Trasferte', '${a.length}'),
          if (a.isNotEmpty) ...[
            pair(
              'Media per viaggio',
              '${fmt(km / a.length)} km • ${euro(sum(a, total) / a.length)}',
            ),
            pair('Media mensile su 12 mesi', euro(sum(a, total) / 12)),
            pair(
              'Proiezione a dicembre',
              euro(
                sum(
                      a.where(
                        (t) => t['date'].substring(0, 7).compareTo(ym) <= 0,
                      ),
                      total,
                    ) *
                    12 /
                    month.month,
              ),
            ),
          ],
        ]),
        for (final k in ['client', 'site', 'code', 'to'])
          box([
            title(
              {
                'client': 'Clienti',
                'site': 'Cantieri',
                'code': 'Commesse',
                'to': 'Destinazioni',
              }[k]!,
            ),
            for (final v in a.map((t) => t[k] ?? '').toSet())
              Builder(
                builder: (_) {
                  final group = a.where((t) => (t[k] ?? '') == v);
                  return pair(
                    '${v == "" ? "Altro" : v} • ${group.length}',
                    "${distance(group)} • ${euro(sum(group, total))}",
                  );
                },
              ),
          ]),
        btn('Registra lettura', () => record('meters'), Icons.speed),
        for (final c in list('cars')) meterStats(c),
      ],
      if (!stats) ...[
        title('Ultime trasferte'),
        if (m.isEmpty) const Text('Nessuna trasferta confermata nel mese.'),
        for (final t in m.take(5)) tripTile(t, false),
        Text(
          '${store.state}   •   Ultima copia locale  ${store.copies.firstOrNull?.substring(5, 21).replaceAll("T", " ") ?? "—"}',
        ),
      ],
    ]);
  }

  Widget meterStats(RowData c) {
    final l = list('meters').where((e) => e['vehicle'] == c['id']).toList()
      ..sort((a, b) => a['date'].compareTo(b['date']));
    if (l.length < 2)
      return Text('${c["car"]} • Servono due letture di fine giornata.');
    final all = val(l.last['odometer']) - val(l.first['odometer']);
    final work =
        sum(
          actual.where(
            (t) =>
                t['vehicle'] == c['id'] &&
                t['date'].compareTo(l.first['date']) > 0 &&
                t['date'].compareTo(l.last['date']) <= 0,
          ),
          meters,
        ) /
        1000;
    return box([
      title(c['car']),
      for (final e in l) pair(it(e['date']), '${e["odometer"]} km'),
      Text('Totale ${fmt(all)} km • Lavoro ${fmt(work)} km'),
      Text(
        all < work || all <= 0
            ? 'Letture incoerenti'
            : 'Se il registro è completo • privati ${fmt(all - work)} km • lavoro ${fmt(work / all * 100)}%',
      ),
    ]);
  }

  Widget tripTile(RowData t, bool check) => box([
    Row(
      children: [
        if (check)
          Checkbox(
            value: selected.contains(t['id']),
            onChanged: (v) {
              if (v == true) {
                selected.add(t['id']);
              } else {
                selected.remove(t['id']);
              }
              refresh();
            },
          ),
        Expanded(
          child: InkWell(
            onTap: () => editTrip(old: t),
            child: column([
              Text('${it(t["date"])}   •   ${t["status"]}  ${t["note"] ?? ""}'),
              title(route(t)),
              Text(
                '${t["client"] ?? ""} ${t["reason"] ?? ""} • ${distance([t])} • ${euro(total(t))}',
              ),
            ]),
          ),
        ),
        PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'Ripeti trasferta') {
              editTrip(seed: {...t, 'dateGps': null});
            }
            if (v == 'Salva modello') {
              editTrip(seed: {...t, 'dateGps': null}, model: true);
            }
            if (v == 'Storico') {
              await confirm(
                'Versioni precedenti',
                list('history')
                    .where((h) => h['record']['id'] == t['id'])
                    .map(
                      (h) =>
                          '${h["at"]} • ${route(h["record"])} • ${euro(total(h["record"]))} • ${h["record"]["status"]}',
                    )
                    .join('\n'),
              );
            }
            if (v == 'Recupera' ||
                v == 'Cestina' &&
                    await confirm('Cestina trasferta?', route(t))) {
              put('trips', {...t, 'trash': v == 'Cestina'});
            }
          },
          itemBuilder: (_) => [
            for (final s in [
              'Ripeti trasferta',
              'Salva modello',
              'Storico',
              if (t['note'] == null)
                t['trash'] == true ? 'Recupera' : 'Cestina',
            ])
              PopupMenuItem(value: s, child: Text(s)),
          ],
        ),
      ],
    ),
  ]);
  Widget calendar() => column([
    for (int i = 1; i <= DateTime(month.year, month.month + 1, 0).day; i++)
      Builder(
        builder: (_) {
          final d = '$ym-${i.toString().padLeft(2, '0')}';
          final a = dated(d);
          return box([
            pair(
              it(d),
              a.isEmpty ? '—' : '${distance(a)} • ${euro(sum(a, total))}',
            ),
            for (final t in a) tripTile(t, false),
          ]);
        },
      ),
  ]);
  Widget directory() {
    final k = ['clients', 'models', 'cars', 'rates'][page - 5];
    final a = list(k).where(
      (e) => e.values.join(' ').toLowerCase().contains(search.toLowerCase()),
    );
    return column([
      line([
        btn(
          'Aggiungi',
          () => k == 'models' ? editTrip(model: true) : record(k),
          Icons.add,
          true,
        ),
        if (k == 'rates')
          btn(
            'Servizio ACI',
            () => launchUrl(
              Uri.parse(
                'https://www.aci.it/servizi/calcolo-costi-chilometrici/',
              ),
            ),
          ),
      ]),
      if (k == 'rates')
        const Text(
          'Verifica il costo specifico per rimborsi. I valori fringe benefit sono solo indicativi.',
        ),
      searchField(),
      if (k == 'clients' || k == 'rates') directoryFiles(k),
      for (final r in a)
        box([
          title(switch (k) {
            'clients' =>
              '${r["client"]} • ${r["site"] ?? ""} ${r["archived"] == true ? "(archiviato)" : ""}',
            'models' => r['name'],
            'cars' => cars[r['id']]!,
            _ =>
              '${cars[r["vehicle"]]} • ${r["year"]} • ${fmt(val(r["rate"]), 4)} €/km',
          }),
          if (k == 'clients')
            Text(
              '${distance(actual.where((t) => t["client"] == r["client"]))} • ${euro(sum(actual.where((t) => t["client"] == r["client"]), total))} per cliente',
            ),
          if (k == 'models') Text(route(r)),
          if (k == 'rates') Text(r['source'] ?? ''),
          line([
            btn(
              'Modifica',
              () =>
                  k == 'models' ? editTrip(old: r, model: true) : record(k, r),
              Icons.edit_outlined,
            ),
            if (k == 'clients' || k == 'models')
              btn('Nuova trasferta', () => editTrip(seed: r), Icons.add),
          ]),
        ]),
    ]);
  }

  Widget searchField() => TextFormField(
    key: ValueKey(resetCounter),
    initialValue: search,
    decoration: const InputDecoration(
      prefixIcon: Icon(Icons.search),
      labelText: 'Cerca',
    ),
    onChanged: (v) {
      search = v;
      selected.clear();
      refresh();
    },
  );

  Widget archive() {
    final notes = page == 9;
    bool inPeriod(String d) => switch (period) {
      'Mese' => d.startsWith(ym),
      'Anno' => d.startsWith(year),
      'Trimestre' =>
        d.startsWith(year) &&
            (int.parse(d.substring(5, 7)) - 1) ~/ 3 == (month.month - 1) ~/ 3,
      'Intervallo' =>
        range != null &&
            !DateTime.parse(d).isBefore(range!.start) &&
            !DateTime.parse(d).isAfter(range!.end),
      _ => true,
    };
    final a =
        list('trips')
            .where(
              (t) =>
                  inPeriod(t['date']) &&
                  (notes ? active(t) : ((t['trash'] == true) == trash)) &&
                  [
                    t['from'],
                    t['to'],
                    t['reason'],
                    t['client'],
                    t['code'],
                    t['notes'],
                    t['project'],
                    t['site'],
                    t['plate'],
                  ].join(' ').toLowerCase().contains(search.toLowerCase()) &&
                  {
                    'client': customer,
                    'code': project,
                    'site': site,
                    'to': dest,
                    'plate': vehicle,
                    'status': status,
                  }.entries.every((e) => e.value == '' || t[e.key] == e.value),
            )
            .toList()
          ..sort(
            (a, b) => order == 'Data'
                ? b['date'].compareTo(a['date'])
                : order == 'Km'
                ? meters(b) - meters(a)
                : total(b) - total(a),
          );
    final picked = a.where((t) => selected.contains(t['id'])).toList();
    final report = (selected.isEmpty ? a : picked).where(active).toList();
    final desc = period == 'Intervallo' && range != null
        ? '${it(range!.start.toString().substring(0, 10))} – ${it(range!.end.toString().substring(0, 10))}'
        : period == 'Trimestre'
        ? 'T${(month.month - 1) ~/ 3 + 1} $year'
        : period == 'Anno'
        ? year
        : period == 'Tutti'
        ? 'Tutti i periodi'
        : label;
    RowData document(String id) => {
      'id': id,
      'date': today(),
      'period': desc,
      'profile': profile,
      'trips': report,
    };
    Widget filter(String label, String k, String v, ValueChanged<String> f) =>
        choose(
          label,
          v,
          {
            '': 'Tutti',
            ...choices(
              list('trips')
                  .map((t) => t[k] ?? '')
                  .whereType<String>()
                  .where((s) => s != ''),
            ),
          },
          (s) {
            selected.clear();
            f(s);
            refresh();
          },
        );
    return column([
      box([
        searchField(),
        grid([
          choose(
            'Periodo',
            period,
            choices(['Mese', 'Trimestre', 'Anno', 'Intervallo', 'Tutti']),
            (v) async {
              if (v == 'Intervallo') {
                final d = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2200),
                );
                if (d == null) return;
                range = d;
              }
              period = v;
              selected.clear();
              refresh();
            },
          ),
          choose('Ordina', order, choices(['Data', 'Km', 'Importo']), (v) {
            order = v;
            refresh();
          }),
          filter('Cliente', 'client', customer, (v) => customer = v),
          filter('Cantiere', 'site', site, (v) => site = v),
          filter('Commessa', 'code', project, (v) => project = v),
          filter('Destinazione', 'to', dest, (v) => dest = v),
          filter('Veicolo', 'plate', vehicle, (v) => vehicle = v),
          filter('Stato', 'status', status, (v) => status = v),
        ], width: 195),
        line([
          if (!notes)
            FilterChip(
              label: const Text('Cestino'),
              selected: trash,
              onSelected: (v) {
                trash = v;
                selected.clear();
                refresh();
              },
            ),
          btn('Azzera filtri', () {
            resetCounter++;
            search = status = site = customer = project = dest = vehicle = '';
            trash = false;
            period = 'Mese';
            selected.clear();
            refresh();
          }, Icons.clear),
          btn(selected.isEmpty ? 'Seleziona tutto' : 'Deseleziona', () {
            selected = selected.isEmpty
                ? a.map<String>((e) => e['id']).toSet()
                : {};
            refresh();
          }, Icons.done_all),
        ]),
        if (!notes && picked.isNotEmpty && !trash)
          choose('Cambia stato selezione', null, choices(states.sublist(1)), (
            s,
          ) async {
            if (picked.any((t) => !active(t) || t['note'] != null) ||
                !await confirm('Aggiorna ${picked.length} trasferte?', s)) {
              msg('Seleziona solo trasferte confermate senza nota');
              return;
            }
            final m = clone(data);
            for (final t in rows(
              m,
              'trips',
            ).where((t) => selected.contains(t['id']))) {
              m['history'].add({
                'id': uid(),
                'at': today(),
                'record': clone(t),
              });
              t['status'] = s;
              if (s == states[3]) {
                t['paid'] = (total(t) / 100).toStringAsFixed(2);
                t['paidAt'] = today();
              }
            }
            selected.clear();
            commit(m);
          }),
        pair(
          '$desc • ${report.length} confermate',
          '${distance(report)} • ${euro(sum(report, total))}',
        ),
        if (report.isNotEmpty) ...[
          exports(document('Riepilogo')),
          if (notes)
            btn(
              'Emetti nota definitiva',
              () async {
                if (report.any((t) => t['note'] != null)) {
                  msg('Escludi le trasferte già rendicontate');
                  return;
                }
                final prefix = 'NS-${today().substring(0, 4)}-';
                final id =
                    prefix +
                    (list(
                              'notes',
                            ).where((n) => n['id'].startsWith(prefix)).length +
                            1)
                        .toString()
                        .padLeft(3, '0');
                final before = data;
                if (!await confirm(
                  'Emetti $id?',
                  "${report.length} trasferte • ${euro(sum(report, total))} • dati e tariffe saranno congelati.",
                ))
                  return;
                if (before != data) {
                  msg('Archivio cambiato, riprova');
                  return;
                }
                final m = clone(data);
                m['notes'].add(clone(document(id)));
                for (final t in rows(
                  m,
                  'trips',
                ).where((e) => report.any((r) => r['id'] == e['id']))) {
                  t['note'] = id;
                  t['sentAt'] = today();
                  if (t['status'] != states[3]) t['status'] = states[2];
                }
                commit(m, force: true);
                selected.clear();
                refresh();
              },
              Icons.lock_outline,
              true,
            ),
        ],
      ]),
      if (notes)
        for (final n in list('notes').reversed)
          box([
            title(
              '${n["id"]} • ${n["period"]} ${n["void"] == true ? "• Annullata" : ""}',
            ),
            exports(n),
            if (n['void'] != true)
              btn('Rettifica', () async {
                if (!await confirm(
                  'Annullare la nota?',
                  'Lo storico resta disponibile. Correggi le trasferte e riemetti con un nuovo numero.',
                ))
                  return;
                final m = clone(data);
                rows(m, 'notes').firstWhere((e) => e['id'] == n['id'])['void'] =
                    true;
                for (final t in rows(
                  m,
                  'trips',
                ).where((e) => e['note'] == n['id'])) {
                  t.remove('note');
                }
                commit(m, force: true);
              }, Icons.edit_note),
          ]),
      if (a.isEmpty) const Text('Nessuna trasferta per questi filtri.'),
      for (final t in a) tripTile(t, true),
    ]);
  }
}

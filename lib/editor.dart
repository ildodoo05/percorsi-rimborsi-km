part of 'main.dart';

typedef Redraw = void Function();
const fields = {
  'profile': {
    'person': 'Nome e cognome',
    'studio': 'Studio',
    'activity': 'Attività',
    'share': 'Quota %',
    'cf': 'Codice fiscale',
    'vat': 'Partita IVA',
    'address': 'Sede',
    'start': 'Partenza abituale',
    'province': 'Provincia',
    'region': 'Regione',
    'email': 'Email',
    'goal': 'Obiettivo km',
    'total': 'Km complessivi previsti',
    'reasons': 'Motivi separati da virgola',
  },
  'clients': {
    'client': 'Cliente',
    'business': 'Ragione sociale',
    'address': 'Indirizzo',
    'project': 'Progetto',
    'code': 'Commessa',
    'site': 'Cantiere',
    'to': 'Indirizzo cantiere',
    'contact': 'Referente',
    'phone': 'Telefono',
    'email': 'Email',
    'notes': 'Note',
  },
  'cars': {
    'car': 'Marca e modello',
    'plate': 'Targa',
    'version': 'Versione',
    'fuel': 'Alimentazione',
    'gear': 'Cambio',
    'cc': 'Cilindrata',
    'kw': 'Potenza kW',
    'registration': 'Immatricolazione',
    'odometer': 'Contachilometri',
    'aci': 'Codice ACI',
  },
  'rates': {
    'year': 'Anno',
    'rate': 'Euro/km',
    'source': 'Fonte',
    'annual': 'Km di riferimento',
  },
  'meters': {'odometer': 'Contachilometri (km)'},
  'expenses': {
    'description': 'Descrizione',
    'amount': 'Importo €',
    'payment': 'Pagamento',
    'code': 'Commessa',
  },
  'login': {
    'url': 'URL Supabase',
    'key': 'Chiave pubblicabile',
    'email': 'Email',
    'password': 'Password',
  },
  'trip': {
    'client': 'Cliente',
    'site': 'Cantiere',
    'project': 'Progetto',
    'code': 'Commessa',
    'startTime': 'Partenza HH:mm',
    'endTime': 'Arrivo HH:mm',
    'notes': 'Note',
  },
  'payment': {
    'paid': 'Ricevuto €',
    'payment': 'Metodo',
    'ref': 'Riferimento bonifico',
  },
};

extension Editor on Hub {
  Future<bool> form(
    String heading,
    List<Widget> Function(Redraw) build,
    Future<String?> Function() save, {
    String action = 'Salva',
  }) async {
    editDepth++;
    store.editing = true;
    String? error;
    bool busy = false;
    try {
      return await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (c) => StatefulBuilder(
              builder: (c, set) {
                void redraw() {
                  if (c.mounted) set(() {});
                }

                return Dialog(
                  insetPadding: const EdgeInsets.all(10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(child: title(heading)),
                              IconButton(
                                onPressed: busy ? null : () => Navigator.pop(c),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: column(build(redraw)),
                            ),
                          ),
                          if (error != null)
                            Text(
                              error!,
                              style: TextStyle(
                                color: Theme.of(c).colorScheme.error,
                              ),
                            ),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      busy = true;
                                      redraw();
                                      try {
                                        error = await save();
                                        if (error == null && c.mounted)
                                          Navigator.pop(c, true);
                                      } catch (_) {
                                        error =
                                            'Controlla i valori, la connessione e lo spazio disponibile.';
                                      }
                                      busy = false;
                                      redraw();
                                    },
                              child: Text(action),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ) ??
          false;
    } finally {
      editDepth--;
      store.editing = editDepth > 0;
      if (editDepth == 0) unawaited(sync());
    }
  }

  Widget field(
    RowData r,
    String k,
    String name,
    Redraw red, {
    int? decimals,
    bool read = false,
  }) => TextFormField(
    key: ValueKey('$k-${r['_refresh']}'),
    initialValue: '${r[k] ?? ''}',
    readOnly: read,
    obscureText: k == 'password' || k == 'repeat',
    maxLines: ['notes', 'reasons', 'body'].contains(k) ? 3 : 1,
    keyboardType: decimals == null
        ? TextInputType.text
        : const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: name),
    onChanged: (v) {
      r[k] = v;
      red();
    },
  );
  Widget formFields(RowData r, String k, Redraw red) =>
      grid([for (final e in fields[k]!.entries) field(r, e.key, e.value, red)]);
  Widget dateField(RowData r, String k, String name, Redraw red) =>
      OutlinedButton.icon(
        icon: const Icon(Icons.calendar_today, size: 16),
        label: Text('$name  ${it(r[k] ?? "")}'),
        onPressed: () async {
          final d = await pick(DateTime.parse(r[k] ?? today()));
          if (d != null) {
            r[k] = d.toString().substring(0, 10);
            red();
          }
        },
      );
  Widget toggle(RowData r, String k, String label, Redraw red) => FilterChip(
    label: Text(label),
    selected: r[k] == true,
    onSelected: (v) {
      r[k] = v;
      red();
    },
  );
  void refill(RowData r, Redraw red) {
    r['_refresh'] = uid();
    red();
  }

  Map<String, String> get cars => {
    for (final c in list('cars')) c['id']: '${c['car']} • ${c['plate']}',
  };
  void rateFor(RowData r) {
    final car = list('cars').where((e) => e['id'] == r['vehicle']).firstOrNull;
    final rate = list('rates')
        .where(
          (e) =>
              e['vehicle'] == r['vehicle'] &&
              e['year'] == r['date'].substring(0, 4),
        )
        .lastOrNull;
    if (car != null) {
      r['car'] = car['car'];
      r['plate'] = car['plate'];
    }
    r['rate'] = rate?['rate'] ?? '';
  }

  Widget files(RowData r, Redraw red, {bool logo = false}) {
    Future<void> attach(String name, Uint8List bytes) async {
      if (bytes.length > 5 * 1024 * 1024) {
        await confirm('File troppo grande', 'Limite per allegato 5 MB');
        return;
      }
      if (logo) r['files'] = [];
      (r['files'] ??= []).add({'name': name, 'bytes': base64Encode(bytes)});
      red();
    }

    return line([
      btn(
        logo ? 'Logo' : 'Allega',
        () => guard(() async {
          final f = (await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['jpg', 'jpeg', 'png', if (!logo) 'pdf'],
            withData: true,
          ))?.files.single;
          if (f != null) await attach(f.name, f.bytes!);
        }),
        Icons.attach_file,
      ),
      if (Platform.isAndroid && !logo)
        btn(
          'Foto',
          () => guard(() async {
            final f = await ImagePicker().pickImage(
              source: ImageSource.camera,
              maxWidth: 1600,
              imageQuality: 80,
            );
            if (f != null) await attach(f.name, await f.readAsBytes());
          }),
          Icons.photo_camera,
        ),
      for (final f in rows(r, 'files'))
        InputChip(
          label: Text(f['name']),
          onPressed: () =>
              guard(() => saveFile(f['name'], base64Decode(f['bytes']))),
          onDeleted: () {
            r['files'].remove(f);
            red();
          },
        ),
    ]);
  }

  Future<bool> record(String k, [RowData? old, RowData? parent]) async {
    final r = old == null
        ? <String, dynamic>{
            'id': uid(),
            'date': parent?['date'] ?? today(),
            'vehicle': cars.keys.firstOrNull,
            'year': year,
            'cat': categories.first,
            'code': parent?['code'] ?? '',
          }
        : clone(old);
    return form(
      {
        'profile': 'Profilo',
        'clients': 'Cliente e cantiere',
        'cars': 'Veicolo',
        'rates': 'Tariffa ACI',
        'meters': 'Lettura',
        'expenses': 'Spesa documentata',
      }[k]!,
      (red) => [
        if (['rates', 'meters'].contains(k))
          choose('Auto', r['vehicle'], cars, (v) {
            r['vehicle'] = v;
            red();
          }),
        if (['expenses', 'meters'].contains(k))
          dateField(r, 'date', 'Data', red),
        if (k == 'expenses') ...[
          choose('Categoria', r['cat'], choices(categories), (v) {
            r['cat'] = v;
            red();
          }),
          toggle(r, 'trace', 'Tracciabile', red),
          const Text(
            'Escludi carburante e costi già coperti dalla tariffa. Verifica la deducibilità.',
          ),
        ],
        formFields(r, k, red),
        if (k == 'clients')
          line([
            toggle(r, 'archived', 'Archiviato', red),
            toggle(r, 'fav', 'Preferito', red),
          ]),
        if (['rates', 'expenses', 'profile'].contains(k))
          files(r, red, logo: k == 'profile'),
      ],
      () async {
        if ((r[fields[k]!.keys.first] ?? '').trim().isEmpty)
          return 'Completa il primo campo';
        if (k == 'cars' && (r['plate'] ?? '').trim().isEmpty)
          return 'Inserisci la targa';
        if (['rates', 'meters'].contains(k) && r['vehicle'] == null)
          return 'Seleziona un veicolo';
        if (k == 'rates' &&
            (!validAmount(r['rate'], 4) ||
                val(r['rate']) <= 0 ||
                val(r['rate']) > 100 ||
                !dateOk("${r['year']}-01-01")))
          return 'Verifica anno e tariffa (max 4 decimali)';
        if (k == 'rates' &&
            list(k).any(
              (x) =>
                  x['id'] != r['id'] &&
                  x['vehicle'] == r['vehicle'] &&
                  x['year'] == r['year'],
            ))
          return 'Modifica la tariffa esistente';
        if (k == 'expenses') {
          if (!validAmount(r['amount'], 2) || val(r['amount']) <= 0)
            return 'Verifica importo';
          (parent!['expenses'] ??= []).removeWhere((e) => e['id'] == r['id']);
          parent['expenses'].add(r);
        } else if (k == 'profile') {
          commit({...data, 'profile': r});
        } else {
          put(k, r);
        }
        return null;
      },
    );
  }

  Future<bool> editTrip({
    RowData? old,
    RowData? seed,
    bool model = false,
  }) async {
    final r = old != null
        ? clone(old)
        : <String, dynamic>{
            'id': uid(),
            'from': profile['start'],
            'vehicle': cars.keys.firstOrNull,
            'ret': false,
            'status': states[1],
            'date': today(),
            'method': 'Manuale',
            'reason': 'Sopralluogo',
            if (seed != null)
              for (final k in [
                'from',
                'to',
                'via',
                'ret',
                'km',
                'back',
                'client',
                'code',
                'site',
                'project',
                'reason',
                'notes',
                'vehicle',
                'track',
                'duration',
                'method',
                'dateGps',
              ])
                if (seed.containsKey(k)) k: seed[k],
          };
    if (old == null) {
      if (r['dateGps'] != null) r['date'] = r['dateGps'];
      if ((r['to'] ?? '') == '' && seed?['address'] != null)
        r['to'] = seed!['address'];
      if (seed?['dateGps'] != null) r['suggested'] = val(r['km']);
      if (seed?['method'] != 'GPS' || seed?['dateGps'] == null) {
        r.remove('track');
        r['method'] = 'Manuale';
      }
      rateFor(r);
    }
    final locked = r['note'] != null;
    String info = '';
    return form(
      model
          ? 'Modello percorso'
          : old == null
          ? 'Nuova trasferta'
          : 'Dettaglio trasferta',
      (red) {
        void change(String k, String v) {
          r[k] = v;
          red();
        }

        Future<void> maps(Future<void> Function() task) async {
          try {
            info = 'Ricerca…';
            red();
            await task();
            info = '';
            refill(r, red);
          } catch (_) {
            info =
                'Servizio non disponibile. Controlla account e backend Maps o inserisci i km manualmente.';
            red();
          }
        }

        return [
          if (r['track'] is List)
            CustomPaint(size: const Size(300, 170), painter: Trace(r['track'])),
          if (locked)
            Text(
              'Inclusa in ${r["note"]}. Rettifica la nota per modificare il percorso.',
            ),
          if (!locked) ...[
            if (model) field(r, 'name', 'Nome modello', red),
            line([
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text(it(r['date'])),
                onPressed: () async {
                  final d = await pick(DateTime.parse(r['date']));
                  if (d != null) {
                    final before = r['date'];
                    r['date'] = d.toString().substring(0, 10);
                    if (before.substring(0, 4) != r['date'].substring(0, 4))
                      rateFor(r);
                    refill(r, red);
                  }
                },
              ),
              toggle(r, 'ret', 'Andata e ritorno', red),
            ]),
            if (cars.isNotEmpty)
              choose('Veicolo', r['vehicle'], cars, (v) {
                r['vehicle'] = v;
                rateFor(r);
                refill(r, red);
              })
            else
              grid([
                field(r, 'car', 'Veicolo', red),
                field(r, 'plate', 'Targa', red),
              ]),
            if (list('clients').isNotEmpty)
              choose(
                'Compila dalla rubrica',
                null,
                {
                  for (final c in list('clients'))
                    if (c['archived'] != true)
                      c['id']: '${c["client"]} • ${c["site"] ?? ""}',
                },
                (v) {
                  final c = list('clients').firstWhere((e) => e['id'] == v);
                  for (final k in ['client', 'site', 'project', 'code', 'to']) {
                    r[k] = c[k] ?? '';
                  }
                  if (r['to'] == '') r['to'] = c['address'];
                  refill(r, red);
                },
              ),
            for (final k in ['from', 'to'])
              Row(
                children: [
                  Expanded(
                    child: field(
                      r,
                      k,
                      k == 'from' ? 'Partenza' : 'Destinazione',
                      red,
                    ),
                  ),
                  if (store.session['access_token'] != null)
                    IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: () => maps(() async {
                        final res = await google('places', {'input': r[k]});
                        if (!mounted) return;
                        final choice = await showDialog<String>(
                          context: context,
                          builder: (c) => SimpleDialog(
                            title: const Text('Google Maps'),
                            children: [
                              for (final s in res['suggestions'] ?? [])
                                SimpleDialogOption(
                                  onPressed: () => Navigator.pop(
                                    c,
                                    s['placePrediction']['text']['text'],
                                  ),
                                  child: Text(
                                    s['placePrediction']['text']['text'],
                                  ),
                                ),
                            ],
                          ),
                        );
                        if (choice != null) r[k] = choice;
                      }),
                    ),
                ],
              ),
            field(r, 'via', 'Tappe in ordine, separate da |', red),
            line([
              btn('Inverti', () {
                final a = r['from'];
                r['from'] = r['to'];
                r['to'] = a;
                r['via'] = (r['via'] ?? '')
                    .toString()
                    .split('|')
                    .reversed
                    .join('|');
                refill(r, red);
              }, Icons.swap_vert),
              btn('Google Maps', () => openMap(r), Icons.map_outlined),
              btn(
                'Posizione',
                () => maps(() async {
                  await permission();
                  final p = await Geolocator.getCurrentPosition();
                  r['from'] = '${p.latitude},${p.longitude}';
                }),
                Icons.gps_fixed,
              ),
            ]),
            if (store.session['access_token'] != null) ...[
              line([
                toggle(r, 'avoidHighways', 'No autostrade', red),
                toggle(r, 'avoidTolls', 'No pedaggi', red),
                toggle(r, 'avoidFerries', 'No traghetti', red),
              ]),
              btn(
                'Calcola percorso stradale',
                () => maps(() => calculate(r)),
                Icons.directions_car,
              ),
            ],
            if (info != '') Text(info),
            if (r['duration'] != null)
              Text(
                "Durata • ${r['duration']} min   Km proposti • ${r['suggested'] ?? '—'}",
              ),
            grid([
              field(
                r,
                'km',
                r['ret'] == true ? 'Km andata' : 'Km effettivi',
                red,
                decimals: 3,
              ),
              if (r['ret'] == true)
                field(r, 'back', 'Km ritorno', red, decimals: 3),
              field(r, 'rate', 'Tariffa €/km', red, decimals: 4),
            ], width: 180),
            if (val(r['rate']) == 0)
              const Text(
                'Tariffa mancante per questo anno. Inseriscila manualmente.',
              ),
            if (r['suggested'] != null && r['suggested'] != meters(r) / 1000)
              field(r, 'correction', 'Motivo correzione km', red),
            choose(
              'Motivi rapidi',
              null,
              choices(
                (profile['reasons'] ?? reasons)
                    .toString()
                    .split(',')
                    .map((s) => s.trim()),
              ),
              (v) {
                r['reason'] = v;
                refill(r, red);
              },
            ),
            field(r, 'reason', 'Motivazione professionale', red),
            formFields(r, 'trip', red),
            if (!model) ...[
              for (final e in rows(r, 'expenses'))
                ListTile(
                  title: Text(e['description']),
                  subtitle: Text(
                    '${e["cat"]} • ${euro(units(e["amount"], 2))}',
                  ),
                  onTap: () async {
                    await record('expenses', e, r);
                    red();
                  },
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      r['expenses'].remove(e);
                      red();
                    },
                  ),
                ),
              btn('Aggiungi spesa', () async {
                await record('expenses', null, r);
                red();
              }, Icons.add),
              files(r, red),
            ],
          ],
          if (!model) ...[
            choose(
              'Stato',
              r['status'],
              choices(locked ? states.sublist(2, 4) : states),
              (v) {
                change('status', v);
                if (v == states[3]) {
                  r['paid'] = (total(r) / 100).toStringAsFixed(2);
                  r['paidAt'] ??= today();
                  refill(r, red);
                }
              },
            ),
            line([
              dateField(r, 'sentAt', 'Presentata', red),
              dateField(r, 'paidAt', 'Pagata', red),
            ]),
            formFields(r, 'payment', red),
          ],
          pair(
            '${fmt(meters(r) / 1000, 3)} km • ${euro(mileage(r))} + ${euro(extra(r))}',
            euro(total(r)),
          ),
          pair('Residuo', euro(total(r) - paid(r))),
        ];
      },
      () async {
        if (model && (r['name'] ?? '').trim() == '') return 'Assegna un nome';
        if (r['status'] != states.first) {
          if (['startTime', 'endTime'].any(
            (k) =>
                (r[k] ?? '') != '' &&
                !RegExp(r'^([01]?[0-9]|2[0-3]):[0-5][0-9]$').hasMatch(r[k]),
          ))
            return 'Controlla gli orari, per esempio 08:15';
          if (r['status'] == states[2]) r['sentAt'] ??= today();
          if (paid(r) > 0) r['paidAt'] ??= today();
          if ([
            'from',
            'to',
            'reason',
            'plate',
            'car',
          ].any((k) => (r[k] ?? '').trim() == ''))
            return 'Completa percorso, motivazione, auto e targa';
          if (!validAmount(r['rate'], 4) ||
              val(r['rate']) <= 0 ||
              val(r['rate']) > 100 ||
              ['km', if (r['ret'] == true) 'back'].any(
                (k) =>
                    !validAmount(r[k], 3) ||
                    val(r[k]) <= 0 ||
                    val(r[k]) > 50000,
              ))
            return 'Controlla km (max 3 decimali) e tariffa (max 4)';
          if (r['suggested'] != null &&
              r['suggested'] != meters(r) / 1000 &&
              (r['correction'] ?? '').trim() == '')
            return 'Indica la correzione';
          if ((r['paid'] ?? '') != '' && !validAmount(r['paid'], 2) ||
              paid(r) > total(r) ||
              r['status'] == states[3] && paid(r) != total(r))
            return 'Verifica il pagamento. Per acconti usa Presentata';
        }
        if (!model &&
            list('trips').any(
              (x) =>
                  x['id'] != r['id'] &&
                  x['trash'] != true &&
                  fingerprint(x) == fingerprint(r),
            ) &&
            !await confirm('Possibile duplicato', 'Vuoi salvare comunque?'))
          return 'Controlla il percorso';
        r.remove('_refresh');
        put(model ? 'models' : 'trips', r);
        month = DateTime.parse(r['date']);
        refresh();
        msg(model ? 'Modello salvato' : 'Trasferta salvata');
        return null;
      },
    );
  }
}

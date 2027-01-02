part of 'main.dart';

extension Tools on Hub {
  Widget exports(RowData n, {List<List<dynamic>>? sim}) {
    final name = '${n["id"]}-${n["date"]}';
    Future<Uint8List> bytes() => pdf(n, simulation: sim);
    return line([
      btn(
        'PDF',
        () => guard(() async => saveFile('$name.pdf', await bytes())),
        Icons.picture_as_pdf,
      ),
      btn(
        'Stampa',
        () => guard(() async {
          await Printing.layoutPdf(onLayout: (_) => bytes());
        }),
        Icons.print_outlined,
      ),
      btn(
        'Excel',
        () => guard(() async => saveFile('$name.xlsx', excel(sim ?? sheet(n)))),
        Icons.grid_on,
      ),
      if (sim == null) ...[
        btn(
          'CSV',
          () => guard(() async => saveFile('$name.csv', csv(sheet(n)))),
          Icons.table_rows_outlined,
        ),
        btn(
          'Allegati ZIP',
          () => guard(() async => saveFile('$name.zip', zip(n))),
          Icons.folder_zip,
        ),
        btn(
          'Condividi',
          () => guard(() async {
            await Printing.sharePdf(
              bytes: await bytes(),
              filename: '$name.pdf',
            );
          }),
          Icons.share,
        ),
        btn('Email', () async {
          final r = <String, dynamic>{
            'subject': 'Nota spese chilometrica - ${n["period"]}',
            'body':
                'Buongiorno,\nin allegato trasmetto il riepilogo delle trasferte professionali e dei rimborsi per ${n["period"]}.\nCordiali saluti\n${profile["person"] ?? ""}',
          };
          await form(
            'Email • allega il PDF nel programma di posta',
            (red) => [
              field(r, 'subject', 'Oggetto', red),
              field(r, 'body', 'Messaggio', red),
            ],
            () async {
              await launchUrl(
                Uri.parse(
                  'mailto:?subject=${Uri.encodeComponent(r["subject"])}&body=${Uri.encodeComponent(r["body"])}',
                ),
              );
              return null;
            },
            action: 'Apri posta',
          );
        }, Icons.email_outlined),
      ],
    ]);
  }

  Widget directoryFiles(String k) {
    final keys = [if (k == 'rates') 'vehicle', ...fields[k]!.keys];
    final table = [
      keys,
      for (final e in list(k)) [for (final key in keys) e[key] ?? ''],
    ];
    return line([
      btn(
        'Excel',
        () => guard(() async => saveFile('$k.xlsx', excel(table))),
        Icons.download,
      ),
      btn(
        'CSV',
        () => guard(() async => saveFile('$k.csv', csv(table))),
        Icons.download,
      ),
      btn(
        'Importa',
        () => guard(() async {
          final f = (await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['csv', 'xlsx'],
            withData: true,
          ))?.files.single;
          if (f == null) return;
          final lines = decodeTable(f.bytes!, f.extension == 'xlsx');
          if (lines.first.join('|') != keys.join('|'))
            throw const FormatException();
          final m = clone(data);
          for (final l in lines.skip(1)) {
            final e = {
              'id': uid(),
              for (int i = 0; i < keys.length; i++) keys[i]: l[i],
            };
            if (k == 'rates' &&
                (!cars.containsKey(e['vehicle']) ||
                    !validAmount(e['rate'], 4) ||
                    val(e['rate']) <= 0 ||
                    val(e['rate']) > 100 ||
                    !dateOk('${e["year"]}-01-01') ||
                    rows(m, k).any(
                      (x) =>
                          x['vehicle'] == e['vehicle'] &&
                          x['year'] == e['year'],
                    )))
              throw const FormatException();
            m[k].add(e);
          }
          if (await confirm(
            'Importazione',
            'Aggiungere ${lines.length - 1} righe?',
          ))
            commit(m, force: true);
        }),
        Icons.upload,
      ),
    ]);
  }

  Future<void> importData(String raw) async {
    final m = restore(raw);
    final a = rows(m, 'trips');
    final days = a.map<String>((t) => t['date']).toList()..sort();
    final seen = list('trips').map(fingerprint).toSet();
    final dup = a.where((t) => !seen.add(fingerprint(t))).length;
    if (await confirm(
      'Sostituire il registro?',
      '${a.length} trasferte • ${days.isEmpty ? "nessun periodo" : "${it(days.first)} – ${it(days.last)}"}\n$dup possibili duplicati rispetto al registro o nel file.\nVerrà creata una copia preventiva. Il ripristino sostituisce anche profilo e note e sarà sincronizzato se hai effettuato l’accesso.',
    )) {
      commit(m, force: true);
      if (days.isNotEmpty) month = DateTime.parse(days.last);
      go(0);
    }
  }

  Widget backups() => column([
    box([
      title('Archivio personale'),
      const Text(
        'I file contengono dati riservati in chiaro. Salvali in un luogo protetto.',
      ),
      line([
        for (final ext in ['json', 'zip'])
          btn(
            'Esporta ${ext.toUpperCase()}',
            () => guard(() async {
              store.snapshot();
              refresh();
              await saveFile(
                'Percorsi-${today()}.$ext',
                ext == 'json'
                    ? Uint8List.fromList(utf8.encode(backup(data)))
                    : zip(data, full: true),
              );
            }),
            Icons.save_alt,
          ),
        btn(
          'Importa JSON o ZIP',
          () => guard(() async {
            final f = (await FilePicker.platform.pickFiles(
              type: FileType.custom,
              allowedExtensions: ['json', 'zip'],
              withData: true,
            ))?.files.single;
            if (f == null) return;
            await importData(readBackup(f.bytes!, f.extension == 'zip'));
          }),
          Icons.upload_file,
          true,
        ),
      ]),
    ]),
    box([
      title('Sincronizzazione'),
      Text(store.state),
      if (store.remote != null) ...[
        const Text(
          'Due versioni diverse. La copia scartata resterà nei backup locali.',
        ),
        for (final b in [true, false])
          btn(b ? 'Usa cloud' : 'Usa questo dispositivo', () async {
            if (await confirm(
              'Risolvi conflitto',
              'Confermi la scelta per l’intero registro?',
            )) {
              store.resolve(b);
              await sync();
            }
          }),
      ],
      if (store.session['refresh_token'] == null)
        btn('Collega account', account, Icons.login)
      else
        line([
          btn('Sincronizza', sync, Icons.sync),
          btn(
            'Disconnetti tutti',
            () => guard(() async {
              await store.logout();
              refresh();
            }),
            Icons.logout,
          ),
        ]),
      ExpansionTile(
        title: const Text('Registro operazioni'),
        children: [Text(store.get('log'))],
      ),
    ]),
    if (store.session['refresh_token'] != null) cloudTools(),
    box([
      title('Copie automatiche e manuali'),
      for (final k in store.copies)
        ListTile(
          title: Text('${it(k.substring(5, 15))} • ${k.substring(16, 24)}'),
          trailing: const Icon(Icons.restore),
          onTap: () => guard(() => importData(store.get(k))),
        ),
    ]),
    ExpansionTile(
      title: const Text('Cancella dati'),
      children: [
        if (store.session['refresh_token'] != null)
          btn(
            'Rimuovi registro cloud',
            () => guard(() async {
              if (!await confirm(
                'Elimina registro remoto?',
                'Scollega prima gli altri dispositivi. Le copie Storage, da cancellare separatamente, e i dati locali resteranno disponibili.',
              ))
                return;
              await store.eraseRemote();
              refresh();
            }),
            Icons.cloud_off,
          ),
        if (store.session['refresh_token'] == null)
          btn(
            'Cancella dati locali',
            () => guard(() async {
              if (tracking.isNotEmpty)
                throw Exception('Concludi il viaggio prima di cancellare');
              if (!await confirm(
                'Eliminazione definitiva',
                'Tutti i dati locali e le copie interne verranno eliminati. Esporta prima un backup.',
              ))
                return;
              if (!await confirm(
                'Confermi la cancellazione?',
                'Questa azione è irreversibile.',
              ))
                return;
              await store.eraseLocal();
              go(0);
            }),
            Icons.delete_forever,
          ),
      ],
    ),
  ]);
  Future<void> account() async {
    final r = <String, dynamic>{'action': 'Accesso'};
    await form(
      'Supabase • archivio personale',
      (red) => [
        const Text(
          'Usa un progetto di fiducia. Al primo accesso il registro locale potrà essere caricato sul tuo account.',
        ),
        choose(
          'Operazione',
          r['action'],
          choices(['Accesso', 'Registrazione', 'Recupero password']),
          (v) {
            r['action'] = v;
            red();
          },
        ),
        formFields(r, 'login', red),
      ],
      () async {
        await store.login(
          r['url'].trim(),
          r['key'].trim(),
          r['email'].trim(),
          r['password'] ?? '',
          {
            'Accesso': 'token?grant_type=password',
            'Registrazione': 'signup',
            'Recupero password': 'recover',
          }[r['action']]!,
        );
        if (r['action'] != 'Accesso') msg('Verifica la tua email');
        return null;
      },
      action: 'Continua',
    );
  }

  Widget settings() => column([
    privacy(),
    box([
      title(profile['person'] ?? 'Profilo personale'),
      Text(profile['studio'] ?? 'Studio professionale'),
      btn('Modifica profilo', () => record('profile', profile), Icons.edit),
      btn('Veicoli', () => go(7), Icons.directions_car),
      btn('Backup e account', () => go(12), Icons.cloud),
      SwitchListTile(
        title: const Text('Modalità scura'),
        value: dark.value,
        onChanged: (v) {
          store.put('dark', v ? '1' : '0');
          dark.value = v;
          refresh();
        },
      ),
    ]),
    box([
      title('Percorsi • $installed'),
      SwitchListTile(
        title: const Text('Aggiorna automaticamente all’avvio'),
        subtitle: Text(updateStatus),
        value: store.get('autoUpdate') != '0',
        onChanged: (v) {
          store.put('autoUpdate', v ? '1' : '0');
          refresh();
        },
      ),
      line([
        btn('Controlla versione', () => guard(updates), Icons.sync),
        btn(
          'Verifica pacchetto',
          () => guard(verifyPackage),
          Icons.verified_user,
        ),
      ]),
      btn(
        'Apri release GitHub',
        () => launchUrl(
          Uri.parse(
            'https://github.com/ildodoo05/percorsi-rimborsi-km/releases',
          ),
        ),
        Icons.update,
      ),
      const Text(
        'Copia locale automatica prima dell’installazione. Ctrl+N crea una trasferta. Ctrl+F apre l’archivio.',
      ),
    ]),
  ]);
  Widget fiscal() {
    final r = <String, dynamic>{
      for (final e in defaults.entries) e.key: e.value.toString(),
      ...data['tax'],
    };
    final results = simulate(r);
    final table = [
      ['Voce', 'Valore'],
      for (final e in r.entries) [e.key, e.value.toString()],
      for (final e in results.entries) [e.key, fmt(e.value)],
      [
        'Ipotesi',
        'Costi e rimborsi attribuiti integralmente. Verificare con il commercialista.',
      ],
    ];
    return column([
      box([
        title('Studio o auto privata • ipotesi'),
        const Text(
          'Verifica con il commercialista. Quote fiscali e attribuzione del ricavo sono separate. Costi e rimborsi attribuiti al 100% sul piano economico. Il rimborso interno si compensa. Aliquote simulate, senza verifica normativa automatica.',
        ),
        line([
          btn(
            'Parametri',
            () async {
              await form(
                'Parametri • valori in euro salvo indicazione',
                (red) => [
                  toggle(r, 'progressive', 'Scaglioni ipotetici', red),
                  line([
                    for (final i in [23, 33, 35, 43])
                      btn('$i%', () {
                        r['IRPEF %'] = '$i';
                        r['progressive'] = false;
                        refill(r, red);
                      }),
                    btn('Km $year', () {
                      r['Km'] = (sum(dated(year), meters) / 1000).toString();
                      refill(r, red);
                    }),
                    btn('Km previsti', () {
                      r['Km'] = profile['goal'];
                      refill(r, red);
                    }),
                  ]),
                  grid([
                    for (final k in defaults.keys)
                      field(r, k, k, red, decimals: 4),
                  ]),
                ],
                () async {
                  if (defaults.keys.any(
                        (k) =>
                            !validAmount(r[k], 4) ||
                            k.endsWith('%') && val(r[k]) > 100,
                      ) ||
                      val(r['Prima soglia']) > val(r['Seconda soglia']) ||
                      val(r['Km']) > val(r['Km totali']))
                    return 'Verifica percentuali, km e soglie';
                  r.remove('_refresh');
                  commit({...data, 'tax': r});
                  return null;
                },
              );
            },
            Icons.tune,
            true,
          ),
          btn('Scenario PDF 33%', () async {
            if (await confirm(
              'Carica ipotesi di confronto?',
              'Sostituisce i parametri. Quota fiscale 100%, rimborsi integralmente deducibili e non tassati solo per questa simulazione.',
            ))
              commit({
                ...data,
                'tax': {
                  'Quota fiscale %': '100',
                  'Rimborsi imponibili %': '0',
                  'Rimborsi deducibili %': '100',
                },
              });
          }, Icons.compare),
        ]),
        Text(
          "Quota ${r['Quota fiscale %']}% • deducibili ${r['Rimborsi deducibili %']}% • imponibili ${r['Rimborsi imponibili %']}% • ${r['progressive'] == true ? 'scaglioni' : 'IRPEF ${r["IRPEF %"]}%'}",
        ),
        for (final k in [
          'Risparmio annuo',
          'Saldo 3 anni',
          'Saldo 5 anni',
        ]) ...[
          pair(k, euro(results[k]! * 100)),
          LinearProgressIndicator(
            value:
                results[k]!.abs() /
                math.max(
                  1,
                  [
                    for (final s in [
                      'Risparmio annuo',
                      'Saldo 3 anni',
                      'Saldo 5 anni',
                    ])
                      results[s]!.abs(),
                  ].reduce(math.max),
                ),
            color: results[k]! < 0 ? Colors.orange : null,
          ),
        ],
        exports({
          'date': today(),
          'period': year,
          'profile': profile,
          'id': 'Simulazione',
        }, sim: table),
      ]),
      box([
        for (final e in results.entries) pair(e.key, fmt(e.value)),
        if (!results.containsKey('Recupero (mesi)'))
          const Text('Nessun recupero con queste ipotesi.'),
      ]),
    ]);
  }

  void openMap(RowData r) => launchUrl(
    Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'origin': r['from'] ?? '',
      'destination': r['to'] ?? '',
      'travelmode': 'driving',
      if ((r['via'] ?? '') != '') 'waypoints': r['via'],
    }),
    mode: LaunchMode.externalApplication,
  );
  Future<RowData> google(String action, RowData p) async {
    await store.token();
    return await store.api(
      '/functions/v1/maps',
      body: {'action': action, ...p},
    );
  }

  Future<void> calculate(RowData r) async {
    final via = (r['via'] ?? '')
        .toString()
        .split('|')
        .where((e) => e.trim() != '')
        .toList();
    int seconds = 0;
    for (final back in [false, if (r['ret'] == true) true]) {
      final res = await google('route', {
        'from': r[back ? 'to' : 'from'],
        'to': r[back ? 'from' : 'to'],
        'via': back ? via.reversed.toList() : via,
        for (final k in ['avoidTolls', 'avoidFerries', 'avoidHighways'])
          k: r[k] == true,
      });
      final routes = rows(res, 'routes');
      if (routes.isEmpty) throw const FormatException();
      int minutes(RowData t) =>
          (val(t['duration'].replaceAll('s', '')) / 60).ceil();
      if (!mounted) return;
      final choice = routes.length == 1
          ? routes.first
          : await showDialog<RowData>(
              context: context,
              builder: (c) => SimpleDialog(
                title: Text(back ? 'Ritorno' : 'Andata'),
                children: [
                  for (final t in routes)
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(c, t),
                      child: Text(
                        '${fmt(t["distanceMeters"] / 1000)} km • ${minutes(t)} min',
                      ),
                    ),
                ],
              ),
            );
      if (choice == null) return;
      seconds += minutes(choice);
      r[back ? 'back' : 'km'] = (choice['distanceMeters'] / 1000)
          .toStringAsFixed(3);
    }
    r['suggested'] = meters(r) / 1000;
    r['method'] = 'Google Routes';
    r['duration'] = seconds;
  }

  Future<void> permission() async {
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied)
      p = await Geolocator.requestPermission();
    if (![
          LocationPermission.always,
          LocationPermission.whileInUse,
        ].contains(p) ||
        !await Geolocator.isLocationServiceEnabled())
      throw Exception('Abilita posizione e autorizzazioni');
  }

  void checkpoint() {
    store.put('gps', tracking.isEmpty ? '' : jsonEncode(tracking));
    refresh();
  }

  Future<void> startGps() async {
    if (Platform.isAndroid &&
        !await Permission.notification.request().isGranted)
      throw Exception('Consenti le notifiche per il viaggio');
    await permission();
    if (tracking.isEmpty)
      tracking = {
        'start': DateTime.now().millisecondsSinceEpoch,
        'day': today(),
        'points': [],
        'meters': 0.0,
      };
    tracking['pause'] = false;
    checkpoint();
    Position? last;
    gps =
        Geolocator.getPositionStream(
          locationSettings: Platform.isAndroid
              ? AndroidSettings(
                  accuracy: LocationAccuracy.high,
                  distanceFilter: 12,
                  intervalDuration: const Duration(seconds: 5),
                  foregroundNotificationConfig:
                      const ForegroundNotificationConfig(
                        notificationTitle: 'Percorsi • GPS',
                        notificationText: 'Registrazione in corso',
                        enableWakeLock: true,
                      ),
                )
              : const LocationSettings(
                  accuracy: LocationAccuracy.high,
                  distanceFilter: 12,
                ),
        ).listen(
          (p) {
            if (p.accuracy > 35 ||
                tracking.isEmpty ||
                tracking['pause'] == true)
              return;
            if (last != null) {
              final d = Geolocator.distanceBetween(
                last!.latitude,
                last!.longitude,
                p.latitude,
                p.longitude,
              );
              final dt =
                  p.timestamp.difference(last!.timestamp).inMilliseconds / 1000;
              if (dt <= 0 || d < math.max(10, p.accuracy)) return;
              if (dt <= 120 && d / dt < 60) {
                tracking['meters'] += d;
              } else {
                tracking['gap'] = true;
              }
            }
            last = p;
            tracking['points'].add([p.latitude, p.longitude]);
            checkpoint();
          },
          onError: (_) {
            pauseGps();
            msg('GPS interrotto. Riprendi quando disponibile.');
          },
          cancelOnError: true,
        );
  }

  Future<void> pauseGps() async {
    await gps?.cancel();
    gps = null;
    tracking['pause'] = true;
    checkpoint();
  }

  Widget gpsPage() {
    final pts = tracking['points'] as List? ?? [];
    return box([
      title('Viaggio reale'),
      const Text(
        'Avvia a veicolo fermo. Le coordinate restano nel recupero locale fino alla conferma o allo scarto. Le pause sono incluse nella durata.',
      ),
      if (tracking.isEmpty)
        btn('Inizia viaggio', () => guard(startGps), Icons.play_arrow, true)
      else ...[
        title('${fmt(tracking["meters"] / 1000, 3)} km • ${pts.length} punti'),
        if (tracking['gap'] == true)
          const Text('Segnale discontinuo. Verifica i km.'),
        if (pts.length > 1)
          CustomPaint(size: const Size(300, 170), painter: Trace(pts)),
        toggle(tracking, 'keep', 'Conserva tracciato', checkpoint),
        if (tracking['pause'] == true)
          btn('Riprendi viaggio', () => guard(startGps), Icons.play_arrow)
        else
          btn('Metti in pausa', pauseGps, Icons.pause),
        btn(
          'Termina viaggio',
          () => guard(() async {
            await pauseGps();
            final seed = <String, dynamic>{
              'dateGps': tracking['day'],
              'km': (tracking['meters'] / 1000).toStringAsFixed(3),
              'method': 'GPS',
              'duration':
                  (DateTime.now().millisecondsSinceEpoch - tracking['start']) ~/
                  60000,
              if (tracking['keep'] == true) 'track': pts,
            };
            if (pts.isNotEmpty &&
                store.session['access_token'] != null &&
                await confirm(
                  'Cerca indirizzi?',
                  'Invia a Google solo le coordinate di partenza e arrivo tramite il backend.',
                )) {
              try {
                for (final k in ['from', 'to']) {
                  seed[k] = (await google('reverse', {
                    'point': (k == 'from' ? pts.first : pts.last).join(','),
                  }))['results'][0]['formatted_address'];
                }
              } catch (_) {
                msg('Completa gli indirizzi a mano');
              }
            }
            if (await editTrip(seed: seed)) {
              tracking = {};
              checkpoint();
            }
          }),
          Icons.stop,
          true,
        ),
        btn('Scarta', () async {
          if (await confirm(
            'Scarta viaggio?',
            'Rimuove anche i punti di recupero.',
          )) {
            await pauseGps();
            tracking = {};
            checkpoint();
          }
        }, Icons.delete_outline),
      ],
    ]);
  }
}

class Trace extends CustomPainter {
  final List points;
  Trace(this.points);
  @override
  void paint(Canvas canvas, Size s) {
    final xs = points.map<double>((p) => p[1]).toList(),
        ys = points.map<double>((p) => p[0]).toList();
    final x = xs.reduce(math.min),
        y = ys.reduce(math.min),
        scale = math.min(
          s.width / math.max(0.00001, xs.reduce(math.max) - x),
          s.height / math.max(.00001, ys.reduce(math.max) - y),
        );
    final path = Path();
    for (int i = 0; i < points.length; i++) {
      final dx = (xs[i] - x) * scale, dy = s.height - (ys[i] - y) * scale;
      if (i == 0) {
        path.moveTo(dx, dy);
      } else {
        path.lineTo(dx, dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.teal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(Trace old) => true;
}

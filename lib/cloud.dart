part of 'main.dart';

extension Cloud on Hub {
  String get owner => store.session['user']['id'];
  String get folder => '/storage/v1/object/percorsi/$owner';
  Future<void> uploadBackup() async {
    await store.token();
    final path =
        '$folder/${DateTime.now().toUtc().toIso8601String().replaceAll(':', '-')}.json';
    await store.api(path, body: jsonDecode(backup(data)));
    store.put('uploaded', today());
    msg('Copia privata caricata');
  }

  Future<List<String>> cloudList() async {
    await store.token();
    final list = await store.api(
      '/storage/v1/object/list/percorsi',
      body: {
        'prefix': '$owner/',
        'limit': 100,
        'sortBy': {'column': 'name', 'order': 'desc'},
      },
    );
    return [
      for (final f in list)
        if (RegExp(r'^[0-9TZ.\-]+\.json$').hasMatch(f['name'])) f['name'],
    ];
  }

  Widget cloudTools() => box([
    title('Copie private • Supabase Storage'),
    const Text(
      'Richiede il bucket privato configurato. Ogni copia contiene anche foto e tracciati salvati. Elimina le copie vecchie per liberare spazio.',
    ),
    SwitchListTile(
      title: const Text('Copia giornaliera durante l’uso'),
      value: store.get('autoCloud') == '1',
      onChanged: (v) {
        store.put('autoCloud', v ? '1' : '0');
        refresh();
      },
    ),
    Text('Ultimo caricamento • ${it(store.get("uploaded"))}'),
    line([
      btn('Crea copia', () => guard(uploadBackup), Icons.cloud_upload_outlined),
      btn(
        'Gestisci copie',
        () => guard(() async {
          final names = await cloudList();
          if (!mounted) return;
          if (names.isEmpty) {
            msg('Nessuna copia disponibile');
            return;
          }
          final file = await showDialog<String>(
            context: context,
            builder: (c) => SimpleDialog(
              title: const Text('Copie in UTC'),
              children: [
                for (final n in names)
                  ListTile(
                    title: Text(n),
                    onTap: () => Navigator.pop(c, n),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => Navigator.pop(c, '!$n'),
                    ),
                  ),
              ],
            ),
          );
          if (file == null) return;
          if (file.startsWith('!')) {
            if (await confirm('Elimina copia cloud?', file.substring(1)))
              await store.api(
                '/storage/v1/object/percorsi',
                method: 'DELETE',
                body: {
                  'prefixes': ['$owner/${file.substring(1)}'],
                },
              );
          } else {
            final raw = await store.api(
              '/storage/v1/object/authenticated/percorsi/$owner/$file',
            );
            await importData(jsonEncode(raw));
          }
        }),
        Icons.history,
      ),
    ]),
  ]);
  Future<void> updates({bool automatic = false}) async {
    if (updating) return;
    updating = true;
    void status(String value) {
      updateStatus = value;
      refresh();
    }

    try {
      status('Controllo in corso…');
      final tag = await latest();
      if (tag == null) {
        status('Versione aggiornata');
        return;
      }
      status('Scaricamento $tag…');
      final file = await fetchUpdate(tag, Platform.isWindows ? setup : apk);
      if (!mounted) return;
      if (store.busy ||
          editDepth > 0 ||
          tracking.isNotEmpty ||
          locked.value ||
          ModalRoute.of(context)?.isCurrent != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          (automatic && store.get('autoUpdate') == '0')) {
        status('$tag pronto • riprova dopo aver chiuso le operazioni in corso');
        return;
      }
      store.snapshot();
      status('Installazione $tag');
      if (Platform.isWindows) {
        await Process.start(file.path, [
          '/VERYSILENT',
          '/SUPPRESSMSGBOXES',
          '/NORESTART',
          '/AUTOSTART=1',
        ], mode: ProcessStartMode.detached);
        exit(0);
      } else {
        final ok = await const MethodChannel(
          'percorsi/update',
        ).invokeMethod<bool>('install', file.path);
        status(
          ok == true
              ? 'Conferma l’aggiornamento in Android'
              : 'Autorizza Percorsi, poi premi Controlla versione',
        );
      }
    } on FormatException {
      status('Aggiornamento bloccato • firma o integrità non valida');
    } catch (_) {
      status('Controllo non riuscito • riprova con una connessione attiva');
    } finally {
      updating = false;
      refresh();
      if (!automatic) msg(updateStatus);
    }
  }

  Future<void> verifyPackage() async {
    final r = <String, dynamic>{};
    if (!await form(
      'Verifica file',
      (red) => [field(r, 'hash', 'SHA-256 da SHA256SUMS.txt', red)],
      () async =>
          RegExp(r'^[0-9a-fA-F]{64}$').hasMatch((r['hash'] ?? '').trim())
          ? null
          : 'Servono 64 caratteri',
      action: 'Scegli file',
    ))
      return;
    final f = (await FilePicker.platform.pickFiles())?.files.single;
    if (f?.path == null) return;
    final h = await sha256.bind(File(f!.path!).openRead()).first;
    if (h.toString() == r['hash'].trim().toLowerCase()) {
      store.snapshot();
      msg('Integrità verificata • copia locale creata. Puoi avviare il file.');
    } else {
      msg('Verifica fallita. Non installare questo file.');
    }
  }
}

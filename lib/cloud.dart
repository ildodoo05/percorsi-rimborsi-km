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
  Future<void> updates() async {
    final r = <String, dynamic>{};
    List releases = [];
    final ok = await form(
      'Verifica release private',
      (red) => [
        const Text(
          'Facoltativo. Usa un token GitHub temporaneo con sola lettura dei contenuti di questo repository. Viene inviato solo ad api.github.com e non viene salvato. Puoi usare anche il browser.',
        ),
        field(r, 'password', 'Token GitHub', red),
      ],
      () async {
        final uri = Uri.https(
          'api.github.com',
          '/repos/ildodoo05/percorsi-rimborsi-km/releases',
        );
        final response = await http
            .get(
              uri,
              headers: {
                'Authorization': 'Bearer ${r["password"]}',
                'Accept': 'application/vnd.github+json',
              },
            )
            .timeout(const Duration(seconds: 15));
        if (response.statusCode != 200)
          return 'Controlla accesso e connessione';
        releases = jsonDecode(utf8.decode(response.bodyBytes));
        return null;
      },
      action: 'Verifica',
    );
    r.clear();
    if (!ok) return;
    if (releases.isEmpty) {
      msg('Nessuna release');
      return;
    }
    final release = releases.first;
    if (!await confirm(
      'Installata 0.1.0-beta.1 • ultima ${release["tag_name"]}',
      '${release["body"]}\n\nCreare una copia locale e aprire i download nel browser?',
    ))
      return;
    store.snapshot();
    await launchUrl(
      Uri.https(
        'github.com',
        '/ildodoo05/percorsi-rimborsi-km/releases/tag/${release["tag_name"]}',
      ),
    );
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

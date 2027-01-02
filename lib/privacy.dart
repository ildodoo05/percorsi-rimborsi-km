part of 'main.dart';

final locked = ValueNotifier(false);
const notices = [
  'Bozze',
  'Dati incompleti',
  'Pagamenti in sospeso',
  'Chiusura mese',
  'Backup',
  'Sincronizzazione',
  'Verifica tariffa annuale',
  'Controlla aggiornamenti',
];

class Gate extends StatefulWidget {
  final Widget child;
  const Gate({required this.child, super.key});
  @override
  State<Gate> createState() => _Gate();
}

class _Gate extends State<Gate> with WidgetsBindingObserver {
  final pin = TextEditingController();
  String hint = '';
  DateTime? hide;
  bool waiting = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    locked.value = store.get('pin') == '1';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pin.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) hide = DateTime.now();
    if (state == AppLifecycleState.resumed &&
        hide != null &&
        DateTime.now().difference(hide!).inSeconds >= 60 &&
        store.get('pin') == '1')
      locked.value = true;
  }

  Future<void> unlock(bool bio) async {
    if (waiting) return;
    waiting = true;
    try {
      final ok = bio
          ? await LocalAuthentication().authenticate(
              localizedReason: 'Sblocca Percorsi',
              biometricOnly: true,
            )
          : await store.vault.read(key: 'percorsi.pin') == digest(pin.text);
      pin.clear();
      if (ok) {
        hint = '';
        locked.value = false;
      } else {
        await Future<void>.delayed(const Duration(seconds: 2));
        hint = 'Verifica non riuscita';
      }
    } catch (_) {
      hint = 'Sblocco non disponibile. Riprova con il PIN.';
    }
    waiting = false;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: locked,
    builder: (_, v, _) => Stack(
      children: [
        Offstage(
          offstage: v,
          child: ExcludeFocus(excluding: v, child: widget.child),
        ),
        if (v)
          Scaffold(
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: box([
                    title('Percorsi • registro bloccato'),
                    TextField(
                      controller: pin,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'PIN'),
                      onSubmitted: (_) => unlock(false),
                    ),
                    btn('Sblocca', () => unlock(false), Icons.lock_open, true),
                    if (Platform.isAndroid && store.get('bio') == '1')
                      btn('Biometria', () => unlock(true), Icons.fingerprint),
                    Text(hint),
                  ]),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

extension Security on Hub {
  Widget privacy() => box([
    title('Accesso locale'),
    const Text(
      'Blocco dell’interfaccia all’avvio e dopo 60 secondi in pausa su Android. Proteggi anche il dispositivo e le copie esportate.',
    ),
    line([
      if (store.get('pin') == '1')
        btn('Blocca ora', () => locked.value = true, Icons.lock),
      btn(store.get('pin') == '1' ? 'Disattiva PIN' : 'Attiva PIN', () async {
        final active = store.get('pin') == '1', r = <String, dynamic>{};
        await form(
          'PIN • da 6 a 12 cifre',
          (red) => [
            field(r, 'password', active ? 'PIN attuale' : 'Nuovo PIN', red),
            if (!active) ...[
              field(r, 'repeat', 'Ripeti PIN', red),
              if (Platform.isAndroid)
                toggle(r, 'bio', 'Consenti biometria', red),
              const Text(
                'Conserva una copia del registro. Se dimentichi il PIN non potrai recuperarlo.',
              ),
            ],
          ],
          () async {
            if (active) {
              if (await store.vault.read(key: 'percorsi.pin') !=
                  digest(r['password'] ?? ''))
                return 'PIN non valido';
              store.put('pin', '0');
              await store.vault.delete(key: 'percorsi.pin');
            } else {
              if (!RegExp(r'^\d{6,12}$').hasMatch(r['password'] ?? '') ||
                  r['password'] != r['repeat'])
                return 'Verifica il PIN';
              await store.vault.write(
                key: 'percorsi.pin',
                value: digest(r['password']),
              );
              store.put('bio', r['bio'] == true ? '1' : '0');
              store.put('pin', '1');
            }
            refresh();
            return null;
          },
        );
      }, Icons.pin),
    ]),
    ExpansionTile(
      title: const Text('Promemoria nella dashboard'),
      children: [
        for (final n in notices)
          SwitchListTile(
            title: Text(n),
            value: store.get(n) != '0',
            onChanged: (v) {
              store.put(n, v ? '1' : '0');
              refresh();
            },
          ),
      ],
    ),
  ]);
  Widget reminders() {
    final now = DateTime.parse(today());
    final pending = [
      list(
        'trips',
      ).any((t) => t['status'] == states.first && t['trash'] != true),
      list('trips').any((t) => t['trash'] != true && (t['to'] ?? '') == ''),
      actual.any((t) => paid(t) < total(t)),
      now.add(const Duration(days: 3)).month != now.month,
      store.copies.isEmpty ||
          DateTime.now()
                  .difference(DateTime.parse(store.copies.first.substring(5)))
                  .inDays >
              7,
      store.state.contains('Errore') || store.remote != null,
      !list('rates').any((r) => r['year'] == '${now.year}'),
      updateStatus.contains('pronto'),
    ];
    return line([
      for (int i = 0; i < notices.length; i++)
        if (pending[i] && store.get(notices[i]) != '0')
          ActionChip(
            avatar: const Icon(Icons.notifications_none, size: 16),
            label: Text(notices[i]),
            onPressed: () {
              status = i == 0 ? states.first : '';
              period = 'Tutti';
              go([3, 3, 3, 9, 12, 12, 8, 13][i]);
            },
          ),
    ]);
  }
}

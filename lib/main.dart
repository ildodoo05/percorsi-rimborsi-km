import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'update.dart';
import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'core.dart';
import 'store.dart';
import 'reports.dart';
import 'tax.dart';
part 'editor.dart';
part 'views.dart';
part 'privacy.dart';
part 'tools.dart';
part 'cloud.dart';

final store = Store();
const pine = Color(0xff103f39), lime = Color(0xffc2ef79);
const pages = [
  'Dashboard',
  'Nuova trasferta',
  'Registrazione GPS',
  'Archivio',
  'Calendario',
  'Clienti e cantieri',
  'Percorsi preferiti',
  'Veicoli',
  'Tariffe ACI',
  'Note spese',
  'Statistiche',
  'Convenienza fiscale',
  'Backup',
  'Impostazioni',
];
const icons = [
  Icons.space_dashboard_outlined,
  Icons.add_circle_outline,
  Icons.my_location,
  Icons.route_outlined,
  Icons.calendar_month_outlined,
  Icons.business_outlined,
  Icons.star_outline,
  Icons.directions_car_outlined,
  Icons.price_change_outlined,
  Icons.description_outlined,
  Icons.bar_chart,
  Icons.balance,
  Icons.cloud_sync_outlined,
  Icons.tune,
];
const months = [
  'Gennaio',
  'Febbraio',
  'Marzo',
  'Aprile',
  'Maggio',
  'Giugno',
  'Luglio',
  'Agosto',
  'Settembre',
  'Ottobre',
  'Novembre',
  'Dicembre',
];
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  await store.open();
  runApp(const App());
}

final dark = ValueNotifier(false);
ThemeData theme(Brightness b) => ThemeData(
  useMaterial3: true,
  brightness: b,
  colorSchemeSeed: const Color(0xff126457),
  scaffoldBackgroundColor: b == Brightness.light
      ? const Color(0xfff3f6f4)
      : const Color(0xff102421),
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    ),
    isDense: true,
    contentPadding: EdgeInsets.symmetric(vertical: 17, horizontal: 14),
  ),
  cardTheme: CardThemeData(
    elevation: 0,
    color: b == Brightness.light ? Colors.white : const Color(0xff1a3531),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
  ),
);

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: dark,
    builder: (_, v, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Percorsi – Gestione rimborsi chilometrici',
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: v ? ThemeMode.dark : ThemeMode.light,
      locale: const Locale('it', 'IT'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('it', 'IT')],
      builder: (c, child) => Gate(child: child!),
      home: const Home(),
    ),
  );
}

Widget line(List<Widget> children) => Wrap(
  spacing: 10,
  runSpacing: 10,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: children,
);
Widget column(List<Widget> children) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: 12,
  children: children,
);
Widget box(List<Widget> children) => Card(
  margin: EdgeInsets.zero,
  child: Padding(padding: const EdgeInsets.all(18), child: column(children)),
);
Widget title(String s) => Text(
  s,
  style: const TextStyle(
    fontWeight: FontWeight.w700,
    fontSize: 18,
    letterSpacing: -.35,
  ),
);
Widget btn(
  String label,
  VoidCallback f, [
  IconData icon = Icons.arrow_forward,
  bool main = false,
]) => main
    ? FilledButton.icon(
        onPressed: f,
        icon: Icon(icon, size: 19),
        label: Text(label),
      )
    : FilledButton.tonalIcon(
        onPressed: f,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
Widget pair(String a, String b) => Row(
  children: [
    Expanded(child: Text(a)),
    const SizedBox(width: 8),
    Flexible(
      child: Text(
        b,
        textAlign: TextAlign.end,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  ],
);
Widget grid(List<Widget> items, {double width = 245}) => LayoutBuilder(
  builder: (_, c) {
    final n = math.min(4, math.max(1, (c.maxWidth / width).floor()));
    return line([
      for (final i in items)
        SizedBox(width: (c.maxWidth - 10 * (n - 1)) / n - .1, child: i),
    ]);
  },
);
Widget choose(
  String label,
  String? selected,
  Map<String, String> opts,
  ValueChanged<String> change,
) => DropdownButtonFormField<String>(
  key: ValueKey('$label$selected'),
  value: opts.containsKey(selected) ? selected : null,
  isExpanded: true,
  decoration: InputDecoration(labelText: label),
  items: [
    for (final k in opts.keys)
      DropdownMenuItem(
        value: k,
        child: Text(opts[k]!, overflow: TextOverflow.ellipsis),
      ),
  ],
  onChanged: (v) => change(v!),
);
Map<String, String> choices(Iterable<String> values) => {
  for (final v in values) v: v,
};

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => Hub();
}

class Hub extends State<Home> {
  bool updating = false;
  String updateStatus = 'Controllo non eseguito';
  int resetCounter = 0;
  int page = 0, editDepth = 0;
  DateTime month = DateTime.parse(today());
  String site = '';
  String search = '',
      status = '',
      period = 'Mese',
      order = 'Data',
      customer = '',
      vehicle = '',
      project = '',
      dest = '';
  DateTimeRange? range;
  Set<String> selected = {};
  bool trash = false;
  Timer? timer;
  StreamSubscription<Position>? gps;
  RowData tracking = {};
  RowData get data => store.data;
  RowData get profile => data['profile'];
  List<RowData> list(String k) => rows(data, k);
  String get ym => month.toString().substring(0, 7);
  String get year => ym.substring(0, 4);
  String get label => '${months[month.month - 1]} $year';
  @override
  void initState() {
    super.initState();
    if (store.get('gps') != '') {
      tracking = jsonDecode(store.get('gps'));
      tracking['pause'] = true;
    }
    timer = Timer.periodic(const Duration(minutes: 1), (_) => sync());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      dark.value = store.get('dark') == '1';
      if (store.get('autoUpdate') != '0' &&
          !Platform.environment.containsKey('FLUTTER_TEST'))
        unawaited(updates(automatic: true));
      sync();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    gps?.cancel();
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  void msg(String s) {
    if (mounted)
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> guard(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      msg(
        'Operazione non riuscita • ${e is FormatException
            ? "Formato non valido"
            : e is Exception && e.toString().startsWith("Exception:")
            ? e.toString().substring(11)
            : "controlla dati, spazio e connessione"}',
      );
    }
  }

  Future<void> sync() async {
    if (editDepth > 0) return;
    if (store.busy) return;
    await store.sync();
    if (store.state == 'Sincronizzato' &&
        store.get('autoCloud') == '1' &&
        store.get('uploaded') != today() &&
        store.get('attempt') != today()) {
      store.put('attempt', today());
      await guard(uploadBackup);
    }
    refresh();
  }

  Future<bool> confirm(String heading, String detail) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(heading),
          content: SingleChildScrollView(child: Text(detail)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Conferma'),
            ),
          ],
        ),
      ) ??
      false;
  void commit(RowData m, {bool force = false}) {
    store.save(m, force: force);
    refresh();
    unawaited(sync());
  }

  void put(String k, RowData r) {
    final m = clone(data);
    final a = rows(m, k);
    final i = a.indexWhere((t) => t['id'] == r['id']);
    if (i < 0) {
      a.add(r);
    } else {
      if (k == 'trips' || k == 'rates')
        m['history'].add({
          'id': uid(),
          'at': DateTime.now().toString(),
          'record': a[i],
        });
      a[i] = r;
    }
    commit(m);
  }

  void go(int i) {
    if (i == 1) {
      editTrip();
      return;
    }
    setState(() {
      if (i != page) {
        search = '';
      }
      page = i;
      selected.clear();
    });
  }

  void shift(int count) {
    setState(() {
      month = DateTime(month.year, month.month + count);
      selected.clear();
    });
  }

  Widget periodBar() => line([
    IconButton(
      onPressed: () => shift(-1),
      icon: const Icon(Icons.chevron_left),
    ),
    TextButton(
      onPressed: () async {
        final d = await pick(month);
        if (d != null)
          setState(() {
            month = d;
            selected.clear();
          });
      },
      child: title(label),
    ),
    IconButton(
      onPressed: () => shift(1),
      icon: const Icon(Icons.chevron_right),
    ),
  ]);
  Future<DateTime?> pick(DateTime initial) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(1900),
    lastDate: DateTime(2200),
  );

  Widget menu(bool drawer) => Material(
    color: pine,
    child: SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(Icons.route_rounded, color: lime, size: 34),
                SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Percorsi',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                for (int i = 0; i < pages.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Material(
                      color: page == i ? lime : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textColor: page == i ? pine : Colors.white,
                        iconColor: page == i ? pine : Colors.white70,
                        leading: Icon(icons[i], size: 21),
                        title: Text(pages[i]),
                        onTap: () {
                          if (drawer) Navigator.pop(context);
                          go(i);
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.cloud_outlined, color: lime),
            title: Text(
              store.state,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            onTap: () {
              if (drawer) Navigator.pop(context);
              go(12);
            },
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 930;
    const tabs = [0, 3, 2, 9];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
            go(1),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            go(3),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          drawer: wide ? null : Drawer(child: menu(true)),
          appBar: wide
              ? null
              : AppBar(
                  title: Text(pages[page]),
                  actions: [
                    IconButton(
                      onPressed: () => go(1),
                      icon: const Icon(Icons.add_circle),
                    ),
                  ],
                ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  height: 66,
                  selectedIndex: math.max(0, tabs.indexOf(page)),
                  onDestinationSelected: (i) => go(tabs[i]),
                  destinations: [
                    for (final i in tabs)
                      NavigationDestination(
                        icon: Icon(icons[i]),
                        label: [
                          'Home',
                          'Archivio',
                          'GPS',
                          'Note',
                        ][tabs.indexOf(i)],
                      ),
                  ],
                ),
          body: Row(
            children: [
              if (wide) SizedBox(width: 238, child: menu(false)),
              Expanded(
                child: SafeArea(
                  child: ListView(
                    key: ValueKey(page),
                    padding: EdgeInsets.all(wide ? 30 : 14),
                    children: [
                      column([
                        if (wide)
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  pages[page],
                                  style: const TextStyle(
                                    fontSize: 29,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -1,
                                  ),
                                ),
                              ),
                              btn(
                                'Nuova trasferta',
                                () => go(1),
                                Icons.add,
                                true,
                              ),
                            ],
                          ),
                        if (!wide && page == 0)
                          btn('Nuova trasferta', () => go(1), Icons.add, true),
                        if (tracking.isNotEmpty && page != 2)
                          btn(
                            'Viaggio in corso • torna al GPS',
                            () => go(2),
                            Icons.gps_fixed,
                          ),
                        if ([0, 3, 4, 9, 10, 11].contains(page)) periodBar(),
                        switch (page) {
                          0 => dashboard(),
                          2 => gpsPage(),
                          3 || 9 => archive(),
                          4 => calendar(),
                          5 || 6 || 7 || 8 => directory(),
                          10 => dashboard(stats: true),
                          11 => fiscal(),
                          12 => backups(),
                          _ => settings(),
                        },
                      ]),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

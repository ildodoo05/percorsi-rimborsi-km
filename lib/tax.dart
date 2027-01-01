import 'dart:math';
import 'core.dart';

const defaults = {
  'Prezzo acquisto': 34028,
  'IVA acquisto': 6039.87,
  'Detrazione origine %': 40,
  'Limite': 18075.99,
  'Deduzione acquisto %': 20,
  'Residuo': 0,
  'Vendita lorda': 15000,
  'IVA %': 22,
  'Imponibile %': 40,
  'Passaggio': 534.20,
  'Gestione': 2666.33,
  'IVA annuale': 480,
  'Assicurazione studio': 810,
  'Assicurazione privata': 1250,
  'Bollo': 269.80,
  'Recupero IVA %': 40,
  'Deduzione auto %': 20,
  'Km': 12000,
  'Km totali': 15000,
  'Tariffa': 0.6578,
  'Quota fiscale %': 50,
  'Quota ricavo %': 100,
  'Rimborsi deducibili %': 0,
  'Rimborsi imponibili %': 100,
  'IRPEF %': 33,
  'Addizionali %': 0,
  'Contributi %': 0,
  'Reddito': 55000,
  'Prima soglia': 28000,
  'Seconda soglia': 50000,
  'Prima %': 23,
  'Seconda %': 33,
  'Terza %': 43,
};
Map<String, num> simulate(RowData r) {
  double n(String k) => val(r[k] ?? defaults[k]);
  double pct(String k) => n('$k %') / 100;
  final cost =
          n('Prezzo acquisto') - n('IVA acquisto') * pct('Detrazione origine'),
      ded = min(cost, n('Limite')) * pct('Deduzione acquisto');
  final sale = n('Vendita lorda'),
      net = sale / (1 + pct('IVA') * pct('Imponibile')),
      gain = max(0.0, net - n('Residuo')),
      taxable = cost > n('Residuo')
          ? gain * min(1.0, ded / (cost - n('Residuo')))
          : 0.0;
  final q = pct('Quota fiscale'),
      vat = n('IVA annuale') * pct('Recupero IVA'),
      studio = n('Gestione') + n('Bollo') + n('Assicurazione studio') - vat,
      priv = n('Gestione') + n('Bollo') + n('Assicurazione privata');
  double tax(double x) {
    x = max(0, x);
    final a = n('Prima soglia'), b = n('Seconda soglia');
    return x * (pct('Addizionali') + pct('Contributi')) +
        (r['progressive'] == true
            ? min(x, a) * pct('Prima') +
                  max(0.0, min(x, b) - a) * pct('Seconda') +
                  max(0.0, x - b) * pct('Terza')
            : x * pct('IRPEF'));
  }

  final income = n('Reddito'), rate = n('Tariffa'), refund = n('Km') * rate;
  double delta(double x) =>
      x * (pct('Rimborsi imponibili') - q * pct('Rimborsi deducibili'));
  double effect(double x) => r['progressive'] == true
      ? tax(income + x) - tax(income)
      : x * (pct('IRPEF') + pct('Addizionali') + pct('Contributi'));
  final saving = -effect(-studio * pct('Deduzione auto') * q),
      benefit = -effect(-refund * pct('Rimborsi deducibili') * q),
      personal = effect(delta(refund)) + benefit;
  final taxGain = effect(delta(refund) + taxable * q) - effect(delta(refund)),
      initial = sale - net * pct('Quota ricavo') + taxGain + n('Passaggio');
  double annual(double km) => studio - saving - priv - effect(delta(km * rate));
  final diff = annual(n('Km'));
  double lo = 0, hi = 1000000;
  for (int i = 0; i < 50; i++) {
    final mid = (lo + hi) / 2;
    if (annual(mid) >= 0) {
      hi = mid;
    } else {
      lo = mid;
    }
  }
  return {
    'Rimborso annuo': refund,
    'Rimborso mensile': refund / 12,
    'Costo ammortizzabile': cost,
    'Ammortamento dedotto': ded,
    'Recupero IVA': vat,
    'Extra assicurazione':
        n('Assicurazione privata') - n('Assicurazione studio'),
    'Studio • incasso lordo': sale,
    'IVA vendita': sale - net,
    'Ricavo netto attribuito': net * pct('Quota ricavo'),
    'Plusvalenza': gain,
    'Plusvalenza imponibile': taxable,
    'Imposta plusvalenza': taxGain,
    'Passaggio': n('Passaggio'),
    'Oneri iniziali': initial,
    'Studio • uscite auto lorde': studio + vat,
    'Studio • rimborsi versati': refund,
    'Privato • spese auto': priv,
    'Privato • rimborsi ricevuti': refund,
    'Beneficio auto studio': saving,
    'Beneficio rimborsi': benefit,
    'Imposta personale rimborsi': personal,
    'Netto studio': studio - saving,
    'Netto privato consolidato': priv - benefit + personal,
    'Risparmio mensile': diff / 12,
    'Risparmio annuo': diff,
    'Saldo 3 anni': 3 * diff - initial,
    'Saldo 5 anni': 5 * diff - initial,
    if (diff > 0) 'Recupero (mesi)': 12 * initial / diff,
    if (annual(hi) >= 0) 'Pareggio (km)': hi,
  };
}

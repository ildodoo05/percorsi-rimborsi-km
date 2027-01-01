# Verifica della beta 0.1.0-beta.1

Il codice applicativo della build è quello del commit 5c925b1. Le aggiunte successive riguardano il piano e la documentazione, compreso un collaudo facoltativo. Dati di prova sintetici. Il profilo privato non è incluso nel repository.

## Risultati locali
- Flutter 3.50.4 • flutter analyze --no-pub senza segnalazioni e dart format senza modifiche.
- flutter test --no-pub • 9 test superati. flutter test --no-pub docs/collaudo_test.dart • 1 test aggiuntivo superato.
- Test 1 • Due istanze SQLite in memoria con trasporto simulato, offline, ripresa, conflitto e scelta della copia, verifica del recupero locale.
- Test 2 • Serializzazione degli allegati con dati sintetici, pedaggio, acconto e residuo.
- Test 3 e 4 • Navigazione fra le sezioni, tariffe per anno, inserimento, modifica, storico, cestino e recupero con viewport 360 × 780 e 1.280 × 920. Verifica visiva delle due dashboard di prova.
- Test 5 • Metri e centesimi, tratte asimmetriche da 60 e 40 km, tappe, mezzo centesimo, anno bisestile, validazione decimale.
- Test 6 • Conversione di backup legacy A/R pagato, verifica di alterazione del contenuto e ripristino ZIP.
- Test 7 • Simulazioni al 33% per due quote di beneficio, risultati sotto.
- Test 8 • PDF con 90 viaggi e rilettura di XLSX con 91 righe inclusa l’intestazione. Il PDF è stato riaperto, con 5 pagine, 5 intestazioni, 90 righe e totale 5.920,20 €. Controllo visivo della prima e ultima pagina.
- Test 9 • Apertura modulo e salvataggio bozza offline tramite interfaccia.
- Test 10 • Emissione di una nota, rifiuto della seconda emissione sulla stessa trasferta, annullamento, modifica e riemissione. Storico di 65,78 € conservato quando il nuovo importo è 78,94 €.

## Riscontri economici
| Km | Rimborso a 0,6578 €/km |
|---:|---:|
|100|65,78 €|
|200|131,56 €|
|1.000|657,80 €|
|12.000|7.893,60 €|

Ipotesi di confronto con deducibilità integrale dei rimborsi e imponibilità personale nulla. Il pulsante Scenario PDF 33% imposta la quota fiscale al 100%. Per l’altro caso cambiare la quota al 50%. Le ipotesi sono da verificare professionalmente.

| Quota | Risparmio annuo | Oneri iniziali | Saldo a 3 anni | Saldo a 5 anni |
|---|---:|---:|---:|---:|
|50%|553,16 €|2.007,59 €|−348,11 €|758,20 €|
|100%|1.738,32 €|2.267,74 €|2.947,21 €|6.423,84 €|

## Build e limiti
La prima pipeline ha evidenziato un errore interno di Android Lint con JDK 17. JDK 21 ha permesso di completare il controllo senza disabilitarlo. La seconda pipeline ha compilato Windows, APK e AAB e verificato la firma beta con apksigner. Nella pipeline finale il runner Windows 2022 ha installato il setup, avviato il programma e verificato la creazione di registro.sqlite. Questa prova non equivale a una sessione interattiva su Windows 10 e 11.

La firma beta Android deve restare la stessa per gli aggiornamenti. Impronta SHA-256 del certificato prevista • 72da7d64c6c8501fdab1e6eaf49e0af543e0d4964b032f7a253a7ca88ed2ba56.

Non sono stati provati account reali, isolamento RLS su Supabase, invio di email, Google Maps con fatturazione, rilevamento su strada, notifiche a schermo spento, biometria, fotocamera e condivisione su telefono fisico, stampa su carta, installazione su tutte le versioni di Windows o upgrade da un’edizione precedente. I widget test non sostituiscono il collaudo su dispositivo. La beta non certifica deducibilità e rimborsi. Per le attività residue vedere TASKS.md.


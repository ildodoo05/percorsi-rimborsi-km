# Percorsi • 0.1.0-beta.1
Stato di ripresa • capitolato 1–30. [x] sviluppato e verificato nel perimetro descritto, [~] parziale o richiede collaudo, [ ] da fare. Non usare dati reali per le prove.

## Fase 1 • struttura e profilo
- [x] 1, 19 • Flutter Windows e Android, Material 3, menu adattivo, grafici, azioni rapide, temi, icona e SQLite locale. Analisi statica e navigazione sintetica a 360 e 1280 pixel.
- [x] 2 • Importazione separata del profilo privato v2 senza viaggi. Dati identificativi esclusi dai sorgenti. Nessuna copia del profilo nella distribuzione GitHub.
- [~] 3 • Dashboard, periodi, confronto disponibili, obiettivi e stato. Ottimizzare per registri grandi e accessibilità con ingrandimento.

## Fase 2 • registrazione
- [x] 4, 9 • Creazione, bozze, tariffe per anno e veicolo, ritorno differenziato, centesimi, correzioni e storico. Test 100, 200, 1.000, 12.000 km e cambio anno.
- [~] 9 • Verificare tariffe con account ACI. Nessun aggiornamento automatico del listino.
- [~] 10, 11 • Stati, pagamenti, ricerca, filtri, multipla, cestino e giustificativi. Verificare modifiche collettive e allegati sui dispositivi.

## Fase 3 • itinerari
- [~] 5 • URL Google Maps e funzione server Places, Routes e geocodifica. Richiede progetto autorizzato e collaudo API. Ricerca con lente, navigatore esterno. Restano cartografia integrata, autocompletamento continuo, recenti e verifica di conformità della conservazione.
- [~] 7, 8 • Rubrica per schede con stesso nome cliente, più cantieri, modelli e ripetizione. Importazioni tabellari dal formato esportato. Migliorare storico per scheda, recenti e campi del foglio rubrica.

## Fase 4 • documenti
- [x] 10, 12 • Calendario a elenco e note numerate congelate con blocco doppia emissione, rettifica e riemissione. PDF sintetico verificato con 90 viaggi su 5 pagine.
- [~] 13 • PDF, XLSX, CSV, JSON, ZIP, stampa, bozza email e condivisione. Collaudare app esterne, loghi, testi eccezionalmente lunghi e stampanti. Giustificativi separati.

## Fase 5 • dati condivisi
- [~] 16 • Auth, RLS, sincronizzazione a registro intero fino a 20 MiB, controllo revisione e conflitti. Test su due client simulati. Mancano progetto e prove reali su due dispositivi, recupero password con pagina esterna, trasferimenti incrementali.
- [~] 17 • Copie automatiche e manuali, controllo integrità, JSON HTML, ZIP, snapshot, Storage. Testare policy e ripristino Storage reale. Nessuna migrazione SQLite successiva alla prima.
- [~] 18 • PIN e biometria Android, sessioni protette, cancellazione e logout. File locali e backup in chiaro. Verificare isolamento fra account e ciclo di vita, cancellare separatamente account Auth ed esportazioni.

## Fase 6 • dispositivo
- [~] 6, 11 • GPS esplicito, notifica, pausa e recupero, indicazione grafica, foto, PDF. Da provare su strada da passeggero, durante blocco schermo e con segnale intermittente.
- [ ] 11 • OCR opzionale.

## Fase 7 • analisi
- [~] 14 • Statistiche per gruppi, grafici, proiezioni e letture con controllo. Completare scostamenti per singolo veicolo e analisi storica estesa.
- [x] 15 • Scenari al 33% verificati al 50% e 100%. Ipotesi esplicite, parametri, scaglioni, saldo, PDF ed Excel. L’app non certifica la normativa. Manca una serie modificabile di spese storiche individuali. Si usa la media.

## Fase 8 • verifiche
- [~] 20 • Promemoria in dashboard configurabili. Mancano notifiche pianificate a processo chiuso e rilevamento tariffe ACI nuove.
- [x] 21 • Nove test con flutter test e prova aggiuntiva con flutter test docs/collaudo_test.dart. Risultati in docs/Verifiche.md.
- [ ] 21 • Prova completa su dispositivo Android fisico, sessioni reali, autorizzazioni e aggiornamento da release precedente.

## Fase 9 • consegna
- [x] 22–24 • Repository main, controlli dati prima dei push, workflow Windows e Linux, segreti di firma fuori dal codice. Controllare ancora visibilità prima e dopo ogni push.
- [x] 25 • Setup Windows eseguito sul runner, processo avviato e SQLite creato. APK e AAB con chiave beta, controllare impronta a ogni release.
- [~] 26 • Solo prerelease privata. Verificare download autenticato e SHA-256 prima della consegna. Non pubblicare sugli store.
- [~] 27 • Verifica release con token temporaneo, controllo SHA-256, copia locale, download via browser e installazione manuale. Testare il prossimo aggiornamento.
- [x] 28–29 • Manuale italiano PDF, istruzioni backend e ricostruzione, cronologia e piano.
- [~] 30 • Conservare il profilo separato e documentare limiti, credenziali necessarie e risultato delle build nella consegna.


## Aggiornamento 0.1.0-beta.2
Il titolare ha autorizzato la pubblicazione del progetto su GitHub. Questa istruzione sostituisce le precedenti indicazioni di visibilità privata. Tenere privati profili e credenziali. Il controllo automatico delle release pubbliche e la verifica Ed25519 sostituiscono il token e il download manuale della beta 1. Verificare sempre entrambe le build e la pubblicazione.

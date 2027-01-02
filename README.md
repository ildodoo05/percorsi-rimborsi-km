# Percorsi – Gestione rimborsi chilometrici
Beta pubblica per Windows x64 e Android. Flutter 3.50.4, SQLite locale. Per iniziare consulta docs/Manuale.pdf. Il profilo personale va importato separatamente nella sezione Backup. Senza configurazione cloud l'app funziona offline.
## Sviluppo
Con Flutter stable 3.50.4 eseguire flutter pub get, flutter analyze e flutter test. Per Windows servono Developer Mode, Visual Studio con C++ desktop e Inno Setup 6, poi scripts/windows.ps1. Per Android usare JDK 21 e Android SDK, poi bash scripts/android.sh. Senza BETA_STORE e BETA_PASSWORD si usa la chiave debug. Per le build CI usare GitHub Secrets BETA_KEYSTORE (JKS base64 alias percorsi) e BETA_PASSWORD. Non commettere dati privati.
Vedere TASKS.md per lo stato e docs/Tecnica.md per servizi e limiti.

Aggiornamenti automatici all’avvio dalla beta 2. Ogni nuova versione su main viene compilata e pubblicata dopo i test. [Release](https://github.com/ildodoo05/percorsi-rimborsi-km/releases) · [Guida tecnica](docs/Tecnica.md)

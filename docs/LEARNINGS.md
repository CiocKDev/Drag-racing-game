# Cose imparate

Memoria comune delle AI. **Leggila tutta prima di lavorare; aggiungi prima di finire.**

Scrivi solo ciò che è stato verificato e che non si capisce leggendo il codice: trappole di Roblox, cause di bug difficili, tentativi falliti, misure di prestazioni. Le regole vanno in AGENTS.md, le scelte di design nel GDD, i compiti in ROADMAP.

Formato, una voce per riga nella sezione giusta:

`- (AAAA-MM-GG) **Fatto in breve.** Perché succede e che cosa fare. File: ...`

Se una voce è diventata falsa, correggila o cancellala. Se ce n'è già una simile, completa quella.

## Strumenti e flusso di lavoro

- (2026-12-27) **Sul PC dell'autore `rojo` da terminale può fallire.** Nel PATH c'è prima Aftman, che non conosce questo progetto. Usare `dev.cmd` e `check.cmd`, oppure mettere `%USERPROFILE%\.rokit\bin` all'inizio del PATH.
- (2026-12-27) **Rojo cancella ciò che non conosce nelle cartelle che gestisce.** Le cartelle di `Assets` e `Lobby` sono protette da `init.meta.json` con `ignoreUnknownInstances`; una nuova sottocartella di modelli deve avere lo stesso file.

- (2026-12-27) **Il lint può fallire per colpa della rete.** Se il messaggio è `Could not collect standard library`, selene non è riuscito a scaricare le API di Roblox: il codice non c’entra. `check.sh` riprova tre volte; se fallisce ancora, rilanciare i controlli. File: scripts/check.sh

- (2026-12-27) **Il plugin Rojo può proporre la copia sbagliata.** Se `dev.cmd` gira nella cartella di `main`, anche il place di un altro ramo offre "Connect": accettando si riceverebbe il codice di `main`. Segno tipico: premendo Play il personaggio cade nel vuoto e manca la strada; controllare il percorso nel titolo della finestra di Studio. Per una prova veloce senza Rojo: `rojo build default.project.json -o DragRacingGame.rbxl` nel ramo e aprire quel file in una seconda finestra di Studio.

- (2026-12-28) **Sul PC dell'autore Python non funziona** (`No module named 'encodings'`: manca la libreria). Per gli script usare Node o `lune run`.
- (2026-12-28) **Con il controllo dello schermo Claude non può giocare in Studio se il place è sotto `.claude/worktrees`.** I tasti vengono rifiutati per il percorso nel titolo della finestra. La corsa va provata dall'autore o con il server MCP di Studio. Con un place costruito nella cartella temporanea della sessione (`rojo build default.project.json -o ...`) invece tasti e click funzionano, con il permesso dell'autore per lo schermo intero. I `print` si leggono nei file di `%LOCALAPPDATA%\Roblox\logs`.
- (2026-12-28) **Pilota automatico per provare molte corse in Studio.** In una copia temporanea del progetto, fuori dalla repo: una funzione in `InputController` che chiama `pressHandler` e un Controller in più che parte, clicca al momento giusto, preme RIGIOCA e scrive l'esito con `print`. Si preme Play una volta e si legge tutto nei log; circa 25 secondi a corsa.

## Luau e API di Roblox

- (2026-12-27) **Le tabelle dei Config lette con una chiave variabile vanno annotate.** Senza `{ Types.RarityTier }` o `{ [string]: ... }` il controllo dei tipi fallisce con `Cannot add indexer to table` o `Cannot iterate over a table without indexer`, anche se i test passano. File: src/ReplicatedStorage/Shared/RaceConfig.luau

## Gara e calcoli

- (2026-12-27) **La rarità mostrata non è una probabilità.** "1 su N" è un numero scenico: per sapere quanto spesso scatta una soglia bisogna simulare molte corse, non leggere N. File: src/ReplicatedStorage/Shared/RaceConfig.luau
- (2026-12-28) **La distanza dipende solo dall'ultima rarità.** A ogni cambio `RaceMath` ricalcola la velocità per arrivare allo scadere esattamente ai metri di quella rarità. Perciò l'ultimo cambio deve lasciare almeno 3 secondi di corsa, altrimenti la velocità schizza: un test lo controlla per ogni auto. File: src/ReplicatedStorage/Shared/RaceMath.luau
- (2026-12-28) **Corse simulate con la prima auto** (errore tipico del giocatore a ogni click → rarità finale mediana): 0,04 s → 740.000; 0,07 s → 87.000; 0,12 s → 5.300; 0,2 s → 280. Quasi uguali con 5 o 6 marce. Circa 2 corse su 1000 dei giocatori più precisi toccano il tetto dei click. File: src/ReplicatedStorage/Shared/RaceConfig.luau
- (2026-12-28) **Frequenza vera degli eventi con la prima auto** (1,2 milioni di corse; errore tipico a ogni comando → nessun evento / Vento / Super Turbo / Mega Nitro / Razzo / Portale): 0,16 s → 94,1 / 3,4 / 1,7 / 0,5 / 0,12 / 0,03%; 0,08 s → 80,5 / 11,1 / 5,9 / 1,9 / 0,48 / 0,17%; 0,04 s → 54,0 / 24,4 / 14,5 / 5,1 / 1,4 / 0,50%. FINE DEL MONDO 0,1% delle sole corse con tutti i cambi azzeccati. Con le soglie iniziali del GDD un giocatore bravo aveva un evento nel 97% delle corse. La tabella si ristampa con `lune run tests/run`. File: src/ReplicatedStorage/Shared/LuckConfig.luau

## Rete e sicurezza

- (2026-12-28) **Il server non deve portare avanti la corsa a ogni istante.** Un click arriva in ritardo: se il server avesse già fatto il cambio automatico, lo rifiuterebbe. `RaceRules` avanza solo fino all'istante scritto nel click, o alla fine. File: src/ReplicatedStorage/Shared/RaceRules.luau
- (2026-12-28) **Client e server danno gli stessi metri solo rifacendo gli stessi passi.** Alla risposta del server `RacePrediction` ricalcola la corsa dall'inizio con le rarità ufficiali; correggere solo la rarità attuale non basta. Se i metri differiscono, a fine corsa compare un `warn`. File: src/ReplicatedStorage/Shared/RacePrediction.luau
- (2026-12-28) **La fortuna si decide in due momenti diversi.** Se l'ultimo cambio è un click il server la estrae subito; se è automatico deve aspettare `MAX_CLICK_DELAY_SECONDS`, perché un click potrebbe ancora arrivare. Per questo `suspenseSeconds` di ogni evento è più lungo di quel ritardo: l'accelerazione parte allo stesso istante su client e server. File: src/ReplicatedStorage/Shared/RaceRules.luau

## Mappa, modelli e prestazioni

- (2026-12-28) **Lunghezza massima della strada senza tremolii: circa 87.000 m** (262.144 studs, cioè 131.072 per lato con la strada centrata sull'origine e 3 studs per metro). Misurato in Studio come oscillazione sullo schermo di una ruota rispetto alla telecamera, a varie lontananze dall'origine: 32.768 studs → 0,07 pixel; 131.072 → 0,19; 262.144 → 0,6; 524.288 → 1,2; 2.097.152 → 4,8. La strada attuale (18.000 m) arriva a 27.000 studs. È una misura calcolata dalle posizioni, non guardata a occhio: prima di superare i 18.000 m di molto, controllare anche a vista. File: src/ReplicatedStorage/Shared/ZoneConfig.luau
- (2026-12-28) **Viaggio di prova di 18.000 m in 30 s** (tasto T, sul PC dell'autore): 706 oggetti costanti, nessun buco, fotogramma più lungo 18 ms a 120 FPS. Sui telefoni non è stato misurato. File: src/StarterPlayer/StarterPlayerScripts/Controllers/MapStreamer.luau
- (2026-12-28) **L'area nascosta del personaggio sta di lato (X = 5000), non lungo Z.** Lungo Z la strada, allungandosi, ci passerebbe sopra. File: src/Workspace/Lobby/HiddenArea.model.json

## Interfaccia, telecamera e suono

- (2026-12-28) **La telecamera va mossa dopo l'auto, nello stesso fotogramma.** In FINE DEL MONDO l'auto fa decine di metri a fotogramma: con la telecamera aggiornata prima, l'auto spariva in lontananza. File: src/StarterPlayer/StarterPlayerScripts/Controllers/RaceController.luau

## Salvataggi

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
- (2026-12-28) **Con il controllo dello schermo Claude non può giocare in Studio se il place è sotto `.claude/worktrees`.** I tasti vengono rifiutati per il percorso nel titolo della finestra. La corsa va provata dall'autore o con il server MCP di Studio.

## Luau e API di Roblox

- (2026-12-27) **Le tabelle dei Config lette con una chiave variabile vanno annotate.** Senza `{ Types.RarityTier }` o `{ [string]: ... }` il controllo dei tipi fallisce con `Cannot add indexer to table` o `Cannot iterate over a table without indexer`, anche se i test passano. File: src/ReplicatedStorage/Shared/RaceConfig.luau

## Gara e calcoli

- (2026-12-27) **La rarità mostrata non è una probabilità.** "1 su N" è un numero scenico: per sapere quanto spesso scatta una soglia bisogna simulare molte corse, non leggere N. File: src/ReplicatedStorage/Shared/RaceConfig.luau
- (2026-12-28) **La distanza dipende solo dall'ultima rarità.** A ogni cambio `RaceMath` ricalcola la velocità per arrivare allo scadere esattamente ai metri di quella rarità. Perciò l'ultimo cambio deve lasciare almeno 3 secondi di corsa, altrimenti la velocità schizza: un test lo controlla per ogni auto. File: src/ReplicatedStorage/Shared/RaceMath.luau
- (2026-12-28) **Corse simulate con la prima auto** (errore tipico del giocatore a ogni click → rarità finale mediana): 0,04 s → 740.000; 0,07 s → 87.000; 0,12 s → 5.300; 0,2 s → 280. Quasi uguali con 5 o 6 marce. Circa 2 corse su 1000 dei giocatori più precisi toccano il tetto dei click. File: src/ReplicatedStorage/Shared/RaceConfig.luau

## Rete e sicurezza

- (2026-12-28) **Il server non deve portare avanti la corsa a ogni istante.** Un click arriva in ritardo: se il server avesse già fatto il cambio automatico, lo rifiuterebbe. `RaceRules` avanza solo fino all'istante scritto nel click, o alla fine. File: src/ReplicatedStorage/Shared/RaceRules.luau
- (2026-12-28) **Client e server danno gli stessi metri solo rifacendo gli stessi passi.** Alla risposta del server `RacePrediction` ricalcola la corsa dall'inizio con le rarità ufficiali; correggere solo la rarità attuale non basta. Se i metri differiscono, a fine corsa compare un `warn`. File: src/ReplicatedStorage/Shared/RacePrediction.luau

## Mappa, modelli e prestazioni

## Interfaccia, telecamera e suono

## Salvataggi

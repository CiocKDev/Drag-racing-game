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
- (2026-12-28) **Pilota automatico per provare molte corse in Studio.** In una copia temporanea del progetto, fuori dalla repo: una funzione in `InputController` che chiama `pressHandler` e un Controller in più che parte, clicca al momento giusto, preme RIGIOCA e scrive l'esito con `print`. Si preme Play una volta e si legge tutto nei log; circa 25 secondi a corsa. Anche la lobby si prova così: `Humanoid:MoveTo` verso gli archi. Play non si può premere in secondo piano: serve lo schermo intero solo per quel click.
- (2026-12-28) **Schermate da vedere senza giocare.** In una copia temporanea del progetto (con `rokit.toml`, altrimenti `rojo` non parte) si cambiano i valori iniziali in `PlayerData.new` e si aggiunge un Controller che dopo qualche secondo apre il pannello o chiama `UIController.showResult` con un risultato finto.
- (2026-12-29) **Provare una gara tra due giocatori da soli:** in Studio, menu Test in alto a sinistra → Server & Clients, 2 giocatori (il contatore accanto a Play parte da 0), Play. Con il pilota automatico qui sopra in una copia temporanea, ogni finestra scrive il suo file di log: si confrontano posizioni e classifica. Dal terminale (`-task StartServer`) non parte.
- (2027-01-01) **Fotografare un istante di una scena veloce in Studio.** Nella copia temporanea il pilota automatico blocca l'ora letta da `RaceController.onFrame` finché non si preme un tasto: tutto si ferma e si fa la schermata. `CaptureService:CaptureScreenshot` in Studio non restituisce niente.
- (2026-12-30) **Se in lobby lo schermo è tutto giallo, rosso o blu non è un difetto della luce:** il personaggio è fermo appena oltre un arco e la telecamera guarda attraverso il suo velo colorato. File: src/Workspace/Lobby/Plaza.model.json

- (2026-12-30) **Nei test di `QueueService` gli argomenti dei messaggi partono dall'id della gara.** `RaceSetup` è `[1]` id, `[2]` setup, `[3]` modalità: con `[2]` si legge la tabella sbagliata. File: tests/QueueServiceTest.luau

## Luau e API di Roblox

- (2026-12-27) **Le tabelle dei Config lette con una chiave variabile vanno annotate.** Senza `{ Types.RarityTier }` o `{ [string]: ... }` il controllo dei tipi fallisce con `Cannot add indexer to table` o `Cannot iterate over a table without indexer`, anche se i test passano. File: src/ReplicatedStorage/Shared/RaceConfig.luau

## Gara e calcoli

- (2026-12-27) **La rarità mostrata non è una probabilità.** "1 su N" è un numero scenico: per sapere quanto spesso scatta una soglia bisogna simulare molte corse, non leggere N. File: src/ReplicatedStorage/Shared/RaceConfig.luau
- (2026-12-28) **La distanza dipende solo dall'ultima rarità.** A ogni cambio `RaceMath` ricalcola la velocità per arrivare allo scadere esattamente ai metri di quella rarità. Perciò l'ultimo cambio deve lasciare almeno 3 secondi di corsa, altrimenti la velocità schizza: ci pensa `getGearLength`, che accorcia le marce di chi è in ritardo. La durata vera di una marcia è `RaceMath.getGearSeconds(run)`, non `car.gearSeconds`. Eccezione: se la rarità crolla quando l'auto ha già superato quei metri, l'auto rallenta e basta. File: src/ReplicatedStorage/Shared/RaceMath.luau
- (2026-12-28) **Corse simulate con la prima auto** (errore tipico del giocatore a ogni click → distanza mediana, corse sotto 100 m, corse con un evento): 0,02 s → 930 m, 0%, 28%; 0,04 s → 730 m, 0%, 14%; 0,08 s → 365 m, 11%, 5%; 0,16 s → 120 m, 46%, 2%; 0,25 s → 60 m, 66%, 1%. Per cambi azzeccati: 1 su 5 → 39 m, 5 su 5 → 890 m. File: src/ReplicatedStorage/Shared/RaceConfig.luau
- (2026-12-28) **Frequenza vera degli eventi con le auto Leggendarie** (errore tipico → nessun evento / Vento / Super Turbo / Mega Nitro / Razzo / Portale / FINE DEL MONDO): 0,16 s → 98,3 / 1,1 / 0,5 / 0,1 / 0 / 0 / 0%; 0,08 s → 94,8 / 3,3 / 1,4 / 0,4 / 0,07 / 0,01 / 0,02%; 0,04 s → 86,7 / 7,7 / 3,8 / 1,4 / 0,4 / 0,13 / 0,03%. Le altre fasce hanno Super Turbo al posto degli eventi riservati; nelle Leggendarie circa metà dei Mega Nitro diventa l'evento proprio. FINE DEL MONDO è 0,1% delle sole corse con tutti i cambi azzeccati. La tabella si ristampa con `lune run tests/run`. File: src/ReplicatedStorage/Shared/LuckConfig.luau
- (2026-12-29) **Con auto più forti si rompe la frenata, poi la strada è troppo corta.** L'ultima auto potenziata al massimo, con la rarità più alta, fa circa 58.000 m anche senza evento: `ROAD_LENGTH` deve restare ben oltre. Dopo un ultimo cambio fortunatissimo l'auto più forte va a migliaia di metri al secondo: `MAX_BRAKE_DISTANCE` e `LuckBoost.brakeSeconds` la fermano dentro la strada. I test lo controllano su tutte le auto di `CAR_LIST`. File: src/ReplicatedStorage/Shared/RaceMath.luau

- (2026-12-30) **Le vittorie contro la stessa compagnia (gare tra amici) stanno solo in memoria del server.** `friendWins` in `RaceService` riparte da zero a ogni riavvio: se serve che durino, vanno salvate nei dati del giocatore con un campo nuovo e la migrazione. File: src/ServerScriptService/Services/RaceService.luau

## Rete e sicurezza

- (2026-12-28) **Il server non deve portare avanti la corsa a ogni istante.** Un click arriva in ritardo: se il server avesse già fatto il cambio automatico, lo rifiuterebbe. `RaceRules` avanza solo fino all'istante scritto nel click, o alla fine. File: src/ReplicatedStorage/Shared/RaceRules.luau
- (2026-12-28) **Client e server danno gli stessi metri solo rifacendo gli stessi passi.** Alla risposta del server `RacePrediction` ricalcola la corsa dall'inizio con le rarità ufficiali; correggere solo la rarità attuale non basta. Se i metri differiscono, a fine corsa compare un `warn`. File: src/ReplicatedStorage/Shared/RacePrediction.luau
- (2026-12-28) **La fortuna si decide in due momenti diversi.** Se l'ultimo cambio è un click il server la estrae subito; se è automatico deve aspettare `MAX_CLICK_DELAY_SECONDS`, perché un click potrebbe ancora arrivare. Per questo `suspenseSeconds` di ogni evento è più lungo di quel ritardo: l'accelerazione parte allo stesso istante su client e server. File: src/ReplicatedStorage/Shared/RaceRules.luau

- (2026-12-30) **Un'ombra è una corsa vera rimandata con gli stessi tempi:** i client non lo sanno e la rifanno dai messaggi. Se cambia `RaceMath` le corse vecchie si scartano da sole (`GhostRun.isValid`); se cambia la forma di `Types.GhostRun` va cambiato `STORE_NAME`. File: src/ServerScriptService/Services/GhostService.luau

## Mappa, modelli e prestazioni

- (2026-12-28) **Lunghezza massima della strada senza tremolii: circa 87.000 m** (262.144 studs, cioè 131.072 per lato con la strada centrata sull'origine e 3 studs per metro). Misurato in Studio come oscillazione sullo schermo di una ruota rispetto alla telecamera, a varie lontananze dall'origine: 32.768 studs → 0,07 pixel; 131.072 → 0,19; 262.144 → 0,6; 524.288 → 1,2; 2.097.152 → 4,8. La strada attuale (68.000 m) arriva a 102.000 studs. È una misura calcolata dalle posizioni: a vista è stata controllata solo fino a 18.000 m. File: src/ReplicatedStorage/Shared/ZoneConfig.luau
- (2026-12-28) **Viaggio di prova di 18.000 m in 30 s** (tasto T, sul PC dell'autore): 706 oggetti costanti, nessun buco, fotogramma più lungo 18 ms a 120 FPS. Sui telefoni non è stato misurato. File: src/StarterPlayer/StarterPlayerScripts/Controllers/MapStreamer.luau
- (2026-12-28) **La lobby è in posizioni fisse, appena dietro il via.** Se cambia la lunghezza della strada in `ZoneConfig` il via si sposta: vanno spostati anche `Plaza` e `Garage` (`tests/LobbyTest.luau` lo segnala). Le auto sulle pedane invece le crea `GarageController` su ogni client, perché ognuno vede le sue. File: src/Workspace/Lobby/Plaza.model.json
- (2026-12-28) **L'area nascosta del personaggio sta di lato (X = 5000), non lungo Z.** Lungo Z la strada, allungandosi, ci passerebbe sopra. File: src/Workspace/Lobby/HiddenArea.model.json

- (2026-12-29) **Copiare un avatar sul client:** `HasAppearanceLoaded` resta `false` e `CharacterAppearanceLoaded` non arriva mai, quindi non aspettarli. Le giunture degli avatar nuovi sono `AnimationConstraint`, non `Motor6D`. File: src/StarterPlayer/StarterPlayerScripts/Controllers/DriverModel.luau
- (2026-12-29) **Un file .blend salva dentro di sé i percorsi del computer**, anche nella finestra dei file: prima di metterlo nella repo pubblica cercarci il nome utente (è compresso con zstd). File: blender/Rusty.blend

- (2026-12-29) **Guardare una zona senza premere Play:** uno script Lune mette i moduli in un `.rbxl` con `Lighting` e telecamera già pronti. Va impostata anche `Camera.Focus` davanti, altrimenti Studio apre la vista girata all'indietro. File: scripts/costruisci-citta.luau

- (2026-12-30) **`Atmosphere` e `ClockTime` quasi non colorano il cielo di Roblox.** Il colore vero lo dà una `Beam` verticale larghissima oltre l'ultimo modulo (`skyLowHex`, `skyHighHex`, `skyOpacity`): si vede solo guardando verso -Z, quindi non va usata in lobby. File: src/StarterPlayer/StarterPlayerScripts/Controllers/ZoneAtmosphere.luau

- (2026-12-31) **Il pilota ha bisogno di almeno 4 studs tra `DriverSeat` e il tetto:** con 3,6 i capelli spuntavano da Bassline. Nella richiesta a Vector va scritto; per abbassarlo basta spostare l'oggetto vuoto nel `.blend`, senza importare di nuovo. File: scripts/prepara-auto.luau

- (2027-01-01) **Modelli invisibili e «Requester does not have permission for Asset» nel log di Studio:** Studio è entrato con un account diverso da quello che possiede i modelli (`12319541247`). Si controlla con `userId=` nel log; non è un errore dei file. File: .claude/skills/vector/SKILL.md
- (2027-01-02) **Spostare a ogni fotogramma un modello di 200 pezzi costa 2,5–4,5 ms, con `PivotTo` e anche con `BulkMoveTo`; saldato con `Weld` a un pezzo ancorato, 0,2 ms.** A 3000 m/s la zona finale è passata da 32 a 90 FPS. Anche togliere e rimettere un modello nella scena costa: si parcheggia lontano. Le zone vanno misurate a velocità da evento raro, non solo normale. File: src/StarterPlayer/StarterPlayerScripts/Controllers/ModelMover.luau
- (2027-01-02) **In Studio appena avviato gli oggetti oltre circa 1000 studs non si disegnano: la qualità automatica sale piano e in mezzo minuto arriva oltre 7000.** Prima di giudicare uno sfondo aspettare 30 secondi da fermi. Sui telefoni può restare bassa: ciò che conta deve esserci anche vicino.

## Interfaccia, telecamera e suono

- (2026-12-30) **Audio liberi in ogni esperienza:** musica di `APMOfficial` (7462718749), effetti di `ProSoundEffects` (7462895450), pochi di Roblox (1). Si cercano senza Studio con `https://apis.roblox.com/toolbox-service/v1/marketplace/3?creatorType=1&creatorTargetId=<id>&keyword=...` (nomi e durate da `/v1/items/details?assetIds=...`). Per scegliere senza ascoltare: `AudioPlayer` + `Wire` + `AudioAnalyzer` in un place di prova danno volume e quota di acuti; quelli acuti o puri (ping) stancano l'autore, e i volumi originali variano anche di 10 volte. File: src/ReplicatedStorage/Shared/SoundConfig.luau
- (2026-12-28) **Gli effetti al passaggio di un punto della strada vanno attaccati alla telecamera.** A queste velocità ciò che resta sul punto (coriandoli, scritte) è già dietro dopo un attimo: `LockedToPart` su una parte che segue la telecamera. File: src/StarterPlayer/StarterPlayerScripts/Controllers/VFXController.luau
- (2026-12-28) **La telecamera va mossa dopo l'auto, nello stesso fotogramma.** In FINE DEL MONDO l'auto fa decine di metri a fotogramma: con la telecamera aggiornata prima, l'auto spariva in lontananza. File: src/StarterPlayer/StarterPlayerScripts/Controllers/RaceController.luau
- (2026-12-28) **Le emoji ignorano `TextColor3`, e `GroupColor3` con il nostro ScreenGui.** Per una sagoma serve un `UIGradient` nero sulla scritta; con `RichText = true` superano i 100 punti. File: src/StarterPlayer/StarterPlayerScripts/Controllers/SouvenirTile.luau
- (2026-12-28) **Nei ScreenGui creati da codice lo `ZIndex` è globale.** Un pannello con `ZIndex` 2 copre i suoi stessi figli: lasciarlo a 1. Per confrontare varianti grafiche senza premere Play basta un place con la ScreenGui in `StarterGui`. File: src/StarterPlayer/StarterPlayerScripts/Controllers/AlbumController.luau

- (2026-12-30) **Le scritte con `TextScaled` si fermano a 100 punti.** Nella ScreenGui si supera il limite con `RichText = true`; nei cartelli conviene abbassare `PixelsPerStud`. File: src/StarterPlayer/StarterPlayerScripts/Controllers/RoadLandmarks.luau
- (2026-12-30) **I colori lungo una `Trail` non si vedono:** dietro l'auto entra nello schermo solo l'inizio della scia. Un arcobaleno si fa con più linee di colore diverso che cambia nel tempo. File: src/StarterPlayer/StarterPlayerScripts/Controllers/CarEffects.luau
- (2026-12-30) **Provare gli effetti senza giocare:** in una copia temporanea, un Controller crea cinque auto con `CarRenderer.create` e ripete un effetto diverso su ognuna: una schermata li mostra tutti. File: src/StarterPlayer/StarterPlayerScripts/Controllers/CarRenderer.luau
- (2026-12-30) **Provare da soli un duello intero:** nella copia temporanea uno script del server manda al client `RaceSetup`, `RaceStart`, `ClickResult` e `RaceResult` con un avversario inventato (va aggiunto a `default.project.json`), e un Controller scrive con `print` che cosa c'è sullo schermo. File: src/StarterPlayer/StarterPlayerScripts/Controllers/RaceController.luau
- (2027-01-01) **Studio non accetta tasti se il place aperto sta sotto `.claude/`:** il controllo del computer li rifiuta. I place di prova vanno in `<copia principale>/build/ModelliVector`; i punti da guardare si fanno scorrere a tempo con un Controller temporaneo. File: .claude/skills/vector/SKILL.md
- (2026-12-30) **Guardare un istante preciso della gara:** nella copia temporanea si sostituisce `workspace:GetServerTimeNow()` di `RaceController` e `InputController` con un orologio che si ferma qualche secondo ai momenti scelti. File: src/StarterPlayer/StarterPlayerScripts/Controllers/RaceController.luau
- (2026-12-30) **I nastri luminosi dritti lungo la strada non si vedono come effetto:** da dietro sembrano linee della corsia. Per il vento servono pezzi che girano attorno all'auto. File: src/ReplicatedStorage/Shared/LuckMotion.luau
- (2026-12-30) **Nei modelli delle auto il bordo alto di `Root` è il tetto, non il cofano:** per il cofano usare `CarRenderer.getHoodHeight`. File: src/StarterPlayer/StarterPlayerScripts/Controllers/LuckShow.luau
- (2026-12-30) **I tempi degli effetti spenti valgono `math.huge`:** nelle formule `infinito - infinito` dà `NaN` e l'effetto resta acceso. Ogni formula va provata anche con `math.huge`. File: src/ReplicatedStorage/Shared/SpectacleMotion.luau
- (2026-12-30) **Guardare l'interfaccia da telefono senza simulatore:** nella copia temporanea si spostano i figli della ScreenGui in un Frame di 844×390 punti e un Controller mostra una schermata per volta con dati finti a ogni tasto. File: src/StarterPlayer/StarterPlayerScripts/Controllers/UIController.luau
- (2026-12-30) **Il contagiri e la carica non sono in scala:** `GaugeMotion.getPosition` porta il momento esatto al centro solo nel disegno. Tempi e zona verde restano in `RaceMath` e `RaceConfig`: non ricavarli dalla posizione sullo schermo. File: src/ReplicatedStorage/Shared/GaugeMotion.luau

## Salvataggi

- (2026-12-28) **In Studio i dati restano solo se il place è pubblicato e ha l'accesso alle API.** Altrimenti ProfileStore usa una memoria finta che riparte da zero a ogni Play e scrive nell'Output `Roblox API services unavailable`. I guasti si provano senza Studio: `tests/DataServiceTest.luau` fa girare il vero ProfileStore con un DataStore finto. File: src/ServerScriptService/Services/DataService.luau
- (2026-12-28) **In Solo, con la prima auto, una buona corsa vale circa 120 monete, una pessima circa 5 e FINE DEL MONDO circa 1.000.** Un nuovo record normale paga un terzo in più. Chi vince un 1v1 tra giocatori medi prende circa 650 monete: i prezzi si contano in vittorie. I prezzi delle auto si controllano in `tests/CarConfigTest.luau`. Valori e prezzi dei potenziamenti si ricavano dall'auto successiva: cambiando un'auto cambiano anche quelli della precedente. File: src/ReplicatedStorage/Shared/RewardConfig.luau

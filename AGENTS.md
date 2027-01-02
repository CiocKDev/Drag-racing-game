# Regole per le AI

Gioco Roblox di drag racing a un tasto. Questo file dice **come** si lavora; [docs/GDD.md](docs/GDD.md) dice **che cosa** si costruisce. L'autore ti dirà solo cosa fare: il resto è qui.

## Dove vanno i token

I token servono al gioco, non alla procedura. Qualità del codice, test e controlli non si tagliano; tutto il resto sì.

- **Un punto si prepara con `bash scripts/punto.sh 1.6`**: ramo, copia di lavoro, punto, sezioni del GDD citate, LEARNINGS e mappa del codice in un colpo solo. Non leggere per intero GDD e ROADMAP; se manca qualcosa cerca con `grep` e apri solo quella sezione.
- **I modelli di Vector si creano con la skill `vector`**, dopo il sì dell'autore: vedi "Spazio e modelli".
- **Si consegna con `bash scripts/consegna.sh`**: unione di `main`, controlli, invio, pull request ed esito di GitHub. Non rifare quei passi a mano.
- Del codice leggi i file che cambierai o userai. Dei test solo quelli dei moduli che tocchi. Non rileggere ciò che hai già letto.
- Raggruppa i comandi in una sola chiamata. Niente subagent, piani scritti, riepiloghi intermedi o documenti non richiesti.
- **I calcoli e le regole si provano con i test, non guardando Studio.** Studio si usa solo per ciò che si vede o si sente: una prova alla fine, con 3 schermate piccole al massimo. Se serve giocare, prova l'autore. Una schermata in più solo per capire un errore.
- Non sistemare, rifinire o ricontrollare i punti già finiti, salvo che il compito li rompa: ci pensano i test.
- Le correzioni chieste dall'autore si fanno e si consegnano: GDD e ROADMAP cambiano solo se cambia una regola del gioco.

Fuori da `/punto` (bug, modifiche libere) leggi solo le voci di [LEARNINGS](docs/LEARNINGS.md) e le sezioni del [GDD](docs/GDD.md) che riguardano la richiesta. Rispetta i segni [R] (deciso dall'autore), [P] e [N] (proposte).

Se le fonti si contraddicono vale quest'ordine: chat dell'autore, GDD, questo file, LEARNINGS. Segnala la differenza. Se manca una decisione di design chiedi; se manca un dettaglio tecnico scegli tu e dillo.

## Come parlare con l'autore

Italiano, risposte brevi, parole semplici. Di' sempre quali file hai cambiato, come provarlo in Studio e cosa non hai potuto provare. Non dire "funziona" se non l'hai eseguito.

## Git

- Mai scrivere direttamente su `main`. Un punto della ROADMAP = un ramo = una pull request. Non anticipare i punti successivi.
- Rami: `feat/1.2-cambio-marcia`, `fix/doppio-click`, `docs/...`, sempre da `origin/main` aggiornato, mai da un altro ramo.
- Commit in italiano con prefisso: `feat: calcolo della distanza`, `fix:`, `docs:`, `test:`, `chore:`.
- Conflitti con `main`: si uniscono (non rebase) senza cancellare il lavoro altrui.
- Mai `push --force`. L'unione in `main` la decide l'autore.
- Tocca solo i file del compito. Niente riformattazioni o riordini di passaggio.
- La repo è pubblica: mai chiavi, token, email o dati personali.

## Copie di lavoro

- Ogni chat che modifica file lavora in una **copia separata** (*git worktree*) in `.claude/worktrees/`, con il suo ramo. Mai due chat nella stessa cartella. Insieme solo i punti che la ROADMAP indica come paralleli.
- **Restano solo la copia del punto in corso e quella del punto precedente.** `punto.sh` elimina le più vecchie se sono già in `main` e senza modifiche non salvate. Non eliminarle a mano.
- Studio si collega a una sola copia per volta. Prima di usare il server MCP di Studio controlla che sia aperto il place del tuo ramo.

## Dove va ogni cosa

Il percorso in `src/` è identico a quello in Studio. **La repo è la fonte di verità:** Rojo copia da qui a Studio. Gli script modificati solo in Studio vanno persi.

| Cosa | Dove |
|---|---|
| Formule, configurazioni, testi, tipi condivisi | `src/ReplicatedStorage/Shared/` |
| Remote, un file ciascuno | `src/ReplicatedStorage/Remotes/<Nome>.model.json` |
| Modelli 3D ed effetti, un `.rbxm` ciascuno | `src/ReplicatedStorage/Assets/{Cars,Brakes,ZoneModules,ZoneHorizons,ZoneAttractions,MapLOD,Souvenirs,VFX}/` |
| Logica del server | `src/ServerScriptService/Services/<Nome>Service.luau` |
| Librerie esterne, mai modificate | `src/ServerScriptService/Vendor/` |
| Logica del client | `src/StarterPlayer/StarterPlayerScripts/Controllers/` |
| File Blender dei modelli finiti | `blender/<Id>.blend` |
| Modelli di Vector già importati, da mettere nei moduli di zona | `blender/<Id>.rbxm` |
| Lobby, divisa in più `.rbxm` | `src/Workspace/Lobby/` |
| Test | `tests/<Modulo>Test.luau` |

I nomi dei moduli sono quelli del GDD 13.3. Non inventarne altri senza motivo; se un modulo cresce troppo, dividilo in una sottocartella (`RaceService/` con `init.luau` e i moduli figli).

`Main`, `ClientMain` e `Loader` non si toccano: ogni ModuleScript messo in `Services` o `Controllers` parte da solo.

## Nomi

Codice in **inglese**; commenti, documenti e testi per i giocatori in **italiano**.

| Elemento | Stile | Esempio |
|---|---|---|
| File, moduli, tipi, istanze, remote | PascalCase | `RaceService`, `CarData` |
| Variabili, funzioni, campi | camelCase | `selectedCar`, `getDistance` |
| Costanti | UPPER_SNAKE | `CLICK_LOCKOUT_SECONDS` |
| Booleani | is / has / can | `isRacing` |
| Id di auto, zone, eventi, souvenir | PascalCase, senza spazi | `"NeonKitsune"`, `"WorldEnd"` |
| Funzioni che gestiscono eventi | on + evento | `onClickReceived` |
| Attributi e tag | PascalCase | `LengthStuds` |

- Niente abbreviazioni (`distance`, non `dist`) e niente nomi generici (`data2`, `temp`, `Manager`).
- L'id è salvato nei dati dei giocatori: dopo la pubblicazione non si rinomina. Il nome mostrato sta in `Texts`.
- Unità: `distance` è sempre in **metri** (anche nei salvataggi) e i tempi sono in **secondi**. Se l'unità è un'altra va nel nome: `lengthStuds`, `delayMs`.
- Istanti presi da `workspace:GetServerTimeNow()`: suffisso `At`, per esempio `greenAt`, `clickedAt`.

## Codice

- Prima riga `--!strict`. Tipi espliciti sulle funzioni pubbliche. `any` solo ai confini, con un commento.
- Ordine nel file: servizi, require, costanti, stato, funzioni private, funzioni pubbliche, `return`.
- `game:GetService(...)`; `task.wait/spawn/delay`, mai `wait/spawn/delay`; `:Connect`, mai `:connect`.
- In `Shared` i require sono relativi, `require("./CarConfig")`: così i test girano fuori da Roblox. Altrove `require(ReplicatedStorage.Shared.CarConfig)`.
- `RaceMath` e i `*Config` sono puri: niente servizi, istanze, orologi o `math.random`. Il numero casuale arriva come parametro.
- Commenti solo per spiegare il perché.
- Chi crea connessioni o istanze le distrugge a fine gara.
- Niente `pcall` che nasconde errori: si usa per DataStore e rete, e si registra con `warn`.

Forma di un Service o Controller:

```lua
--!strict
-- Una riga: che cosa fa questo modulo.

local RaceService = {}

-- Prepara lo stato e collega gli eventi. Non deve aspettare (niente task.wait o WaitForChild lunghi).
function RaceService.init() end

-- Parte quando tutti gli init sono finiti: qui si possono usare gli altri moduli e aspettare.
function RaceService.start() end

return RaceService
```

`init` e `start` sono facoltativi. Due Service non si richiedono a vicenda: la parte comune va in un modulo a sé.

## Regole del gioco da non rompere

- **Numeri** solo nei `*Config`, con commento `-- provvisorio` finché l'autore non li conferma. Aggiungere un'auto, una zona o un evento deve richiedere solo la configurazione (e il suo modello).
- **Il server decide** fortuna, rarità, distanza, monete, souvenir. Il client manda solo quando ha cliccato e mostra il risultato.
- Ogni remote ricevuto dal server si controlla: tipi, `NaN`, possesso, stato della gara, frequenza.
- `LuckReveal` parte solo al momento fortuna, mai prima.
- **Le auto non usano la fisica:** ancorate, senza collisioni, mosse via CFrame da `RaceMath` a passo fisso.
- I remote esistono già in `Remotes`: non crearne da codice. Per uno nuovo aggiungi il file e la riga nel GDD 13.5.
- I testi per i giocatori stanno solo in `Shared/Texts`.
- Dati salvati: ogni campo nuovo ha un valore predefinito; se cambia la forma, aumenta `version` e scrivi la migrazione.
- Solo contenuti originali o con licenza valida: niente marchi, niente personaggi di *Cars*. Niente script da modelli del Toolbox.

## Spazio e modelli

**[R] Ogni modello 3D nuovo o da rifare si crea seguendo [docs/MODELLI.md](docs/MODELLI.md)**, da leggere prima di iniziare. **Per ogni modello importante** (auto, modo di fermarsi, oggetto grande o in primo piano, souvenir, effetto) **Claude chiede sempre prima se farlo con Vector**, anche fuori da `/punto`: una domanda sola per tutti i modelli. Se l'autore dice sì, Claude usa la skill `vector` e fa tutto lui sul computer dell'autore, che approva solo lo stile. Senza un sì non ne fa una sua versione, salvo che l'autore gliela chieda. Gli sfondi delle zone li fa Claude, senza chiedere. **[R] Prima si riusano i modelli già fatti**, trasformati in modo che non si riconoscano (regole in `docs/MODELLI.md`): a Vector si chiede solo ciò che manca. `punto.sh` mostra già il metodo quando serve.

Scelte tecniche provvisorie, valide per tutti finché non cambiano qui:

- Si corre verso **-Z** (il davanti di Roblox). La strada è centrata sull'origine: il via è a Z positivo, la fine a Z negativo. Le corsie sono affiancate su X. L'asfalto è a Y = 0.
- Il rapporto metri/studs è una sola costante in `RaceMath`.
- **Auto:** Model con `PrimaryPart` chiamata `Root`, davanti verso -Z, pivot al centro a livello dell'asfalto. Ruote `WheelFL`, `WheelFR`, `WheelRL`, `WheelRR`. Attachment `DriverSeat`, `TrailLeft`, `TrailRight`, `ExhaustLeft`, `ExhaustRight`: `Trail*` al centro dei fanali posteriori ed `Exhaust*` sulla bocca degli scarichi, perché da lì escono scie e fiamme. Nome del Model = id in `CarConfig`. Dettagli dei potenziamenti (GDD 8.1) nella cartella `Upgrades` del Model: un Model per livello, nome = id in `UpgradeConfig` + livello, per esempio `StartSpeed2`; si vedono quelli fino al livello comprato.
- **Modo di fermarsi (GDD 8.2):** `Assets/Brakes/<id auto>`, pivot nel punto in cui si lega alla coda, esteso verso +Z (dietro). Massimo 6 studs di larghezza, 9 di lunghezza e 3 sopra il pivot, per non coprire l'auto. Si apre e si chiude con la scala, come fa `CarParachute`, che resta per le auto senza modello.
- **Bombola del Mega Nitro:** `Assets/VFX/NitroBottle`, in piedi, pivot al centro della base, ugello in alto. Larga al massimo 1,6 studs e alta 3,4. `LuckShow` ne mette due sul cofano e aggiunge le fiamme; senza modello si vedono solo quelle degli scarichi.
- **Vernici:** le parti dell'auto che cambiano colore hanno l'attributo `PaintSlot` = `Body` (carrozzeria) o `Accent` (secondo colore); le altre non si verniciano mai.
- **Ruote:** i pezzi che girano con una ruota, come i cerchi, hanno l'attributo `Wheel` = nome della ruota.
- **Pezzi che pulsano a ritmo**, come le casse di Bassline: attributo `Pulse` = ritardo in parti di battito, da 0 a 1. Lo mettono gli script ai pezzi chiamati `SpeakerCone…` e `Wave1`, `Wave2`…, uno per cono: crescono attorno al loro centro.
- **Modulo di zona:** Model con pivot all'inizio, al centro della strada, a Y = 0, che si estende verso -Z. Attributo `LengthStuds`. Nome: id zona + numero, `IceZone01`.
- **Lati della strada** (misure della Città al Neon, valide per tutte le zone), in studs dal centro: fino a 38 niente sotto i 40 di altezza; da 41 marciapiede; da 62 modelli in primo piano, alti 28–68; da 150 sfondo medio, 120–200; da 300 sfondo lontano, 210–340. Un modulo è lungo 300 studs e ha al massimo 300 pezzi. Ordine dei moduli, cielo, luce e musica: `modules` e `look` in `ZoneConfig`. Portale d'ingresso: `portal`, sempre in `ZoneConfig`; lo costruisce `RoadLandmarks`, non serve un modello.
- **Elementi animati:** attributo `Motion` (i nomi sono in `SceneryMotion`) e `MotionPhase` da 0 a 1. **Insegne:** attributo `SignText` sul pannello, chiave di `Texts.SCENERY_SIGNS`; la scritta va sulla faccia +Z.
- **Paesaggio (in ogni zona nuova):** `horizon` in `ZoneConfig` elenca i modelli di `Assets/ZoneHorizons`. Ad auto veloce scorre più piano della strada (`LandscapeMath`): **ciò che si deve riconoscere sta qui**, non nei moduli. Un tratto è lungo 1500 studs, largo fino a 12000, con al massimo 280 pezzi e niente entro 240 dal centro (tranne il mare di fondo): da 250 a 480 i giganti, alti 200–350, poi lo sfondo lontano. `goal` è il traguardo che si vede da tutta la zona. In queste zone i moduli hanno solo il bordo strada e tre oggetti grandi per lato, alti 40–70, entro 120 dal centro. L'esempio è `costruisci-arcobaleno`.
- **Attrazione (obbligatoria in ogni zona nuova, GDD 6.3):** `Assets/ZoneAttractions/<id zona>`, pivot al centro della strada a Y = 0, al massimo 150 pezzi. Il Model `Mover`, con `PrimaryPart` nel punto attorno a cui gira e davanti verso -Z, fa il movimento `motion` di `AttractionMath`: per una zona nuova se ne aggiunge uno. Il resto sta fermo. Attributi, in parti del movimento da 0 a 1: `BurstAt` e `BurstCount` sui `ParticleEmitter` (con `LockedToPart`), `ShowAt` sui pezzi che compaiono, `JumpAt` con `JumpHeight` e `JumpLength` in studs sugli schizzi. Sta nel paesaggio e scorre con lui: dove passa, i tratti di `ZoneHorizons` restano liberi. Dove, a che distanza, quanto dura e il suono: `attraction` in `ZoneConfig`. Mai sotto i 40 studs sopra la strada. L'esempio è `costruisci-arcobaleno`.
- **`MapLOD/<id zona>`:** la zona intera semplificata, stessi pivot e verso dei moduli, `LengthStuds` = lunghezza della zona. **Souvenir:** `Assets/Souvenirs/<id>`, largo al massimo 4 studs, centro sull'origine, davanti verso -Z; senza modello si vede l'emoji.
- Tutto `Anchored = true`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false` (la lobby può avere collisioni).
- Un modello finito va salvato come `.rbxm` nella cartella giusta: se resta solo in Studio, le altre AI non lo vedono. Mai due AI sullo stesso `.rbxm`: git non può unirli.

## Prima di finire

1. Logica nuova in `Shared`: aggiungi i test in `tests/`. Bug corretto: aggiungi il test che lo avrebbe trovato, se possibile.
2. Verifica una per una le voci "Finito quando" del punto. `[x]` in ROADMAP solo se sono tutte provate, o confermate dall'autore.
3. In LEARNINGS solo ciò che farebbe perdere tempo a un'altra AI: al massimo due voci per punto, due righe ciascuna. Correggi o cancella quelle superate.
4. Se hai cambiato una regola, un nome o una struttura, aggiorna il documento nella stessa pull request.
5. Durante il lavoro i controlli sono `bash scripts/check.sh` (Windows: `check.cmd`); alla fine li esegue `consegna.sh`.

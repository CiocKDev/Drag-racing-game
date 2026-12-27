# Regole per le AI

Gioco Roblox di drag racing a un tasto. Questo file dice **come** si lavora; [docs/GDD.md](docs/GDD.md) dice **che cosa** si costruisce. L'autore ti dirà solo cosa fare: il resto è qui.

## Prima di scrivere codice

1. Leggi [docs/GDD.md](docs/GDD.md): la sezione 0 e quelle del tuo compito. Rispetta i segni [R], [P] e [N].
2. Leggi tutto [docs/LEARNINGS.md](docs/LEARNINGS.md): errori e scoperte delle AI precedenti.
3. Trova il punto in [docs/ROADMAP.md](docs/ROADMAP.md): i punti sotto "Dopo" devono essere già fatti. Leggi le sezioni del GDD che cita e chiedi subito ciò che è sotto "Serve l'autore".
4. Guarda le pull request aperte: se una tocca gli stessi file, fermati e dillo all'autore.
5. Cerca nel codice se quello che ti serve esiste già.

Se le fonti si contraddicono vale quest'ordine: chat dell'autore, GDD, questo file, LEARNINGS. Segnala la differenza. Se manca una decisione di design chiedi; se manca un dettaglio tecnico scegli tu e dillo.

## Come parlare con l'autore

Italiano, risposte brevi, parole semplici. Di' sempre quali file hai cambiato, come provarlo in Studio e cosa non hai potuto provare. Non dire "funziona" se non l'hai eseguito.

## Git

- Mai scrivere direttamente su `main`. Un punto della ROADMAP = un ramo = una pull request. Non anticipare i punti successivi.
- Ramo: `feat/1.2-cambio-marcia`, `fix/doppio-click`, `docs/...`, partendo da `main` aggiornato.
- Apri subito la pull request come bozza: così le altre AI vedono che cosa stai toccando.
- Commit in italiano con prefisso: `feat: calcolo della distanza`, `fix:`, `docs:`, `test:`, `chore:`.
- Prima di chiedere l'unione: riporta `main` nel tuo ramo con `git merge origin/main` (non rebase), risolvi i conflitti senza cancellare il lavoro altrui, esegui i controlli.
- Mai `push --force`. L'unione in `main` la decide l'autore.
- Tocca solo i file del compito. Niente riformattazioni o riordini di passaggio.
- La repo è pubblica: mai chiavi, token, email o dati personali.

## Più chat insieme

- Ogni chat che modifica file lavora in una **copia separata** (*git worktree*) con il suo ramo. Mai due chat nella stessa cartella.
- Insieme solo i punti che la ROADMAP indica come paralleli. Gli altri, uno alla volta.
- Studio si collega a una sola copia per volta. Per provare un ramo: chiudi l'altra finestra di `dev.cmd`, avvia `dev.cmd` dalla cartella di quel ramo e apri il **suo** `DragRacingGame.rbxl`.
- Prima di usare il server MCP di Studio controlla che sia aperto il place del tuo ramo: potrebbe essere quello di un'altra chat.
- Un worktree si elimina solo dopo che il suo ramo è unito o l'autore lo ha scartato.

## Dove va ogni cosa

Il percorso in `src/` è identico a quello in Studio. **La repo è la fonte di verità:** Rojo copia da qui a Studio. Gli script modificati solo in Studio vanno persi.

| Cosa | Dove |
|---|---|
| Formule, configurazioni, testi, tipi condivisi | `src/ReplicatedStorage/Shared/` |
| Remote, un file ciascuno | `src/ReplicatedStorage/Remotes/<Nome>.model.json` |
| Modelli 3D ed effetti, un `.rbxm` ciascuno | `src/ReplicatedStorage/Assets/{Cars,ZoneModules,MapLOD,VFX}/` |
| Logica del server | `src/ServerScriptService/Services/<Nome>Service.luau` |
| Librerie esterne, mai modificate | `src/ServerScriptService/Vendor/` |
| Logica del client | `src/StarterPlayer/StarterPlayerScripts/Controllers/` |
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
- **Il server decide** fortuna, giudizi, distanza, monete, souvenir. Il client manda solo quando ha cliccato e mostra il risultato.
- Ogni remote ricevuto dal server si controlla: tipi, `NaN`, possesso, stato della gara, frequenza.
- `LuckReveal` parte solo al momento fortuna, mai prima.
- **Le auto non usano la fisica:** ancorate, senza collisioni, mosse via CFrame da `RaceMath` a passo fisso.
- I remote esistono già in `Remotes`: non crearne da codice. Per uno nuovo aggiungi il file e la riga nel GDD 13.5.
- I testi per i giocatori stanno solo in `Shared/Texts`.
- Dati salvati: ogni campo nuovo ha un valore predefinito; se cambia la forma, aumenta `version` e scrivi la migrazione.
- Solo contenuti originali o con licenza valida: niente marchi, niente personaggi di *Cars*. Niente script da modelli del Toolbox.

## Spazio e modelli

Scelte tecniche provvisorie, valide per tutti finché non cambiano qui:

- Si corre verso **-Z** (il davanti di Roblox). La strada è centrata sull'origine: il via è a Z positivo, la fine a Z negativo. Le corsie sono affiancate su X. L'asfalto è a Y = 0.
- Il rapporto metri/studs è una sola costante in `RaceMath`.
- **Auto:** Model con `PrimaryPart` chiamata `Root`, davanti verso -Z, pivot al centro a livello dell'asfalto. Ruote `WheelFL`, `WheelFR`, `WheelRL`, `WheelRR`. Attachment `DriverSeat`, `TrailLeft`, `TrailRight`, `ExhaustLeft`, `ExhaustRight`. Nome del Model = id in `CarConfig`.
- **Modulo di zona:** Model con pivot all'inizio, al centro della strada, a Y = 0, che si estende verso -Z. Attributo `LengthStuds`. Nome: id zona + numero, `IceZone01`.
- Tutto `Anchored = true`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false` (la lobby può avere collisioni).
- Un modello finito va salvato come `.rbxm` nella cartella giusta: se resta solo in Studio, le altre AI non lo vedono. Mai due AI sullo stesso `.rbxm`: git non può unirli.

## Controlli prima di finire

1. `bash scripts/check.sh` (Windows: `check.cmd`): formato, lint, tipi, test, build. È lo stesso controllo della pull request. Se non puoi eseguirlo, aspetta l'esito su GitHub.
2. Logica nuova in `Shared`: aggiungi i test in `tests/`. Bug corretto: aggiungi il test che lo avrebbe trovato, se possibile.
3. Se hai il server MCP di Roblox Studio: avvia il gioco, leggi la console, prova il compito. Per PvP servono almeno 2 giocatori simulati.
4. Verifica una per una le voci "Finito quando" del tuo punto, poi mettilo `[x]` in ROADMAP. Di' all'autore che cosa vedrà di nuovo premendo Play.
5. Scrivi in LEARNINGS ciò che farebbe risparmiare tempo a un'altra AI. Niente diario.
6. Se hai cambiato una regola, un nome o una struttura, aggiorna il documento nella stessa pull request.

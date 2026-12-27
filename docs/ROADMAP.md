# Compiti

Ordine di lavoro ricavato dal GDD, sezione 14. Stato: `[ ]` da fare, `[x]` fatto e unito. Un compito in corso si riconosce dalla sua pull request aperta.

Ogni AI modifica solo la riga del proprio compito. **Dipende da** = deve essere già unito in `main`. Due compiti si possono fare insieme solo se le dipendenze di entrambi sono fatte e i file sono diversi.

## Fase 0: Base

- [x] **0.1** Struttura della repo, regole, controlli automatici

## Fase 1: Prototipo

Si passa oltre quando cliccare è già divertente senza grafica.

- [ ] **1.1** Tipi condivisi e prime configurazioni con valori provvisori: poche auto, poche zone, tutti gli eventi. File: `Shared/Types`, `CarConfig`, `ZoneConfig`, `LuckConfig`, `Texts`. Dipende da: 0.1
- [ ] **1.2** Calcolo della corsa: giudizi, velocità, distanza, eventi, passo fisso. Test compresa la simulazione di 1 su 1000. File: `Shared/RaceMath`, `tests/RaceMathTest`. Dipende da: 1.1
- [ ] **1.3** Gara Solo sul server: stati, controllo dei click, estrazione, risultato. File: `Services/RaceService`, `Services/QueueService`. Dipende da: 1.2
- [ ] **1.4** Gara Solo sul client con forme semplici: tasto unico, auto, telecamera, strada grigia. File: `InputController`, `RaceController`, `CarRenderer`, `CameraController`, `MapStreamer`. Dipende da: 1.2
- [ ] **1.5** Interfaccia di gara: semaforo, contagiri, distanza, giudizio, risultati. File: `UIController`. Dipende da: 1.4
- [ ] **1.6** Prova completa in Studio e regolazione delle finestre dei click, anche su telefono emulato. Dipende da: 1.3, 1.5
- [ ] **1.7** Prova tecnica: lunghezza massima della strada senza tremolii. Risultato in LEARNINGS. Dipende da: 1.4

## Fase 2: Ciclo base

- [ ] **2.1** Salvataggi con ProfileStore. File: `Services/DataService`, `Vendor/ProfileStore`. Dipende da: 1.6
- [ ] **2.2** Monete, record normale e fortunato, scoperta delle zone. File: `Shared/RewardConfig`, `RaceService`. Dipende da: 2.1
- [ ] **2.3** Acquisto e selezione delle auto, con interfaccia. File: `Services/ShopService`, interfaccia garage. Dipende da: 2.2
- [ ] **2.4** Souvenir e Album. File: `Shared/SouvenirConfig`, `Services/AlbumService`, interfaccia album. Dipende da: 2.2
- [ ] **2.5** Lobby semplice con archi e concessionaria. File: `Workspace/Lobby`. Dipende da: 1.6
- [ ] **2.6** Prime zone e auto con modelli veri. File: `Assets/`. Dipende da: 1.7
- [ ] **2.7** Traguardo più vicino a fine corsa. Dipende da: 2.3

## Fase 3: PvP

- [ ] **3.1** Code e abbinamento 1v1 e Multiplayer. File: `Services/QueueService`. Dipende da: 2.2
- [ ] **3.2** Gara con più giocatori: avversari, classifica, disconnessioni, gare contemporanee. File: `RaceService`, `RaceController`, `CarRenderer`. Dipende da: 3.1
- [ ] **3.3** Gare tra amici, bonus amici, rivincita. Dipende da: 3.2

## Fase 4: Spettacolo

- [ ] **4.1** Effetti di partenza, cambi, scie, sorpassi. File: `VFXController`, `Assets/VFX`. Dipende da: 3.2
- [ ] **4.2** Suoni e musica. File: `SoundController`. Dipende da: 3.2
- [ ] **4.3** Telecamera completa e zoom sulla mappa. File: `CameraController`, `Assets/MapLOD`. Dipende da: 2.6, 3.2
- [ ] **4.4** Scene degli eventi rari e FINE DEL MONDO. Dipende da: 4.1, 4.2, 4.3

## Fase 5: Contenuti

- [ ] **5.1** Altre zone, una pull request per zona. Dipende da: 2.6
- [ ] **5.2** Altre auto, una pull request per gruppo. Dipende da: 2.6
- [ ] **5.3** Corsa guidata e primi minuti. Dipende da: 2.4, 2.5
- [ ] **5.4** Classifiche, podio, maxischermo. File: `Services/LeaderboardService`. Dipende da: 2.5, 3.2
- [ ] **5.5** Box con monete offline. File: `Services/BoxService`. Dipende da: 2.3, 2.5
- [ ] **5.6** Missioni e regalo giornaliero. File: `Shared/MissionConfig`, `Services/MissionService`. Dipende da: 2.4
- [ ] **5.7** Eventi del server e meteo. File: `Shared/EventConfig`, `Services/ServerEventService`. Dipende da: 2.4

## Fase 6: Pubblicazione

- [ ] **6.1** Statistiche. File: `Services/MetricsService`. Dipende da: 5.3
- [ ] **6.2** Impostazioni, accessibilità, controller, qualità Bassa. Dipende da: 4.4
- [ ] **6.3** Prestazioni su telefoni di fascia media. Dipende da: 5.1, 6.2
- [ ] **6.4** Traduzione inglese. File: `Shared/Texts`. Dipende da: 5.7
- [ ] **6.5** Bilanciamento e tutti i controlli del GDD 15. Dipende da: 6.3

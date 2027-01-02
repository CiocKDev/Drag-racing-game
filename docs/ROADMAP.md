# Roadmap

Dal progetto vuoto al gioco completo. Ogni punto aggiunge qualcosa che si **vede e si prova** premendo Play.

## Come si usa

- Un punto = una chat = un ramo = una pull request. Si seguono in ordine, salvo quelli indicati come paralleli.
- Stato nel titolo: `[ ]` da fare, `[x]` finito. In corso = ha una pull request aperta. Ogni AI cambia solo lo stato del proprio punto, nella stessa pull request.
- **Dopo** = punti che devono essere già in `main`.
- **Finito quando** si aggiunge ai controlli di AGENTS.md: se una voce non è stata provata, il punto non è finito.
- **GDD** = sezioni da leggere e rispettare per intero. Se qui manca un dettaglio, vale il GDD.
- I numeri sono sempre provvisori e stanno nei `*Config`. Ciò che appartiene a un punto successivo non si anticipa.
- **Serve l'autore** = cosa che l'AI non può fare o decidere da sola: va chiesta all'inizio.

## Fase 0: Base

### [x] 0.1 Struttura della repo
Cartelle, regole per le AI, controlli automatici.

## Fase 1: Prototipo

Tutto grigio e senza grafica. Si va avanti solo se cliccare è già divertente.

### [x] 1.1 La prima corsa
- **Vedrai:** premi Play, il semaforo si accende, tieni premuto per caricare il motore e al verde un'auto a blocchi parte su una strada grigia. Allo scadere del tempo si ferma e leggi i metri.
- **Da fare:** `RaceMath` a passo fisso con potenziale, rarità della partenza (da 1 su 2 in su, numeri scenici) e distanza; un'auto in `CarConfig`; durata della corsa in un solo valore. Semaforo con luci gialle a ritmo costante e verde. Partenza a pressione prolungata: carica corta, giusta, motore bruciato e partenza mancata. Auto ancorata mossa via CFrame, telecamera dietro e in alto, distanza grande e tempo rimasto. Personaggio fermo in un'area nascosta.
- **Finito quando:** a parità di fortuna caricare bene porta più lontano che caricare poco; più la rarità è alta più si va lontano; motore bruciato o tasto non premuto al verde valgono 0 metri e la corsa finisce comunque; i test di `RaceMath` danno la stessa distanza con FPS diversi.
- **GDD:** 2, 4.1, 4.3, 5.1, 13.1 · **File:** `Shared/{Types,RaceMath,RaceConfig,CarConfig,Texts}`, `InputController`, `RaceController`, `CarRenderer`, `CameraController`, `UIController`, `tests/RaceMathTest`
- **Dopo:** 0.1
- **Serve l'autore:** confermare che la corsa ha una durata fissa uguale per tutti (GDD 2, regola 3).

### [x] 1.2 Il cambio marcia
- **Vedrai:** il contagiri si riempie, clicchi nella zona verde e la rarità "1 su N" sale o scende. La velocità cambia di conseguenza.
- **Da fare:** contagiri con zona verde e numero della marcia; ogni cambio, un solo click, aggiorna l'unica rarità della corsa con precisione e fortuna; colore e velocità seguono il numero; la scala resta quella del GDD 4.3 anche con molte marce; marce alte più lunghe; zona verde più stretta dopo un cambio azzeccato e più larga dopo uno sbagliato; limitatore e cambio automatico che abbassa la rarità; blocco dopo ogni click. Spazio, click, tocco, `A` e `R2`.
- **Finito quando:** a parità di fortuna una corsa precisa batte una mediocre, che batte una sbagliata; il numero non scende mai sotto 1 su 2 e i soli click non arrivano a 1 su 1.000.000.000.000; nei test cliccare a raffica rende meno che giocare male a tempo; i tre tipi di comando funzionano.
- **GDD:** 4, 12 · **File:** `RaceMath`, `RaceConfig`, `CarConfig`, `InputController`, `RaceController`, `UIController`, `tests/RaceMathTest`
- **Dopo:** 1.1

### [x] 1.3 Risultato ufficiale e RIGIOCA
- **Vedrai:** a fine corsa una schermata con distanza e rarità finale. Premi RIGIOCA e riparti subito, quante volte vuoi.
- **Da fare:** la gara passa sotto il controllo del server: stati della gara, remote `RaceSetup`, `RaceReady`, `RaceStart`, `Click`, `ClickResult`, `RaceResult`, controllo di ogni click, fortuna della rarità estratta dal server (ora la estrae `RaceController`), cambio automatico se un click manca o non è valido. Il client anima subito e il server decide.
- **Finito quando:** client e server mostrano la stessa rarità e gli stessi metri, anche con ritardo di rete simulato; click falsi, doppi, nel futuro o fuori ordine sono rifiutati; dieci corse di fila non lasciano istanze o connessioni.
- **GDD:** 12 (fine corsa), 13.1, 13.4, 13.5, 13.6 · **File:** `Services/RaceService`, `RaceController`, `UIController`
- **Dopo:** 1.2

### [x] 1.4 La strada lunghissima
- **Vedrai:** la strada non finisce più: attraversi zone di colori diversi, con il nome della zona e cartelli dei metri.
- **Da fare:** `ZoneConfig` con tutte le zone del GDD, lunghezze crescenti e un colore ciascuna; `MapStreamer` che riutilizza moduli grigi davanti e poco dietro l'auto; corsie con spartitraffico basso; cartelli della distanza. Prova tecnica della lunghezza massima senza tremolii.
- **Finito quando:** un comando di prova porta l'auto fino in fondo senza buchi né scatti; il numero di moduli in memoria resta costante; la lunghezza massima misurata è scritta in LEARNINGS.
- **GDD:** 6.1, 6.2, 13.2 · **File:** `Shared/ZoneConfig`, `MapStreamer`, `CarRenderer`, `UIController`
- **Dopo:** 1.3

### [x] 1.5 Il momento fortuna
- **Vedrai:** dopo l'ultimo cambio il numero della rarità gira e si ferma. Se supera una soglia scatta Vento a favore, Super Turbo o di più; rarissimamente schizza a 1 su 1.000.000.000.000: FINE DEL MONDO, che ti porta in fondo alla mappa.
- **Da fare:** `LuckConfig` con le soglie di rarità dei livelli da 1 a 5 e la scintilla di FINE DEL MONDO (esce davvero 1 volta su 1000 a chi azzecca tutti i cambi, mostra 1 su 1.000.000.000.000); fortuna e scintilla estratte dal server; tetto alla rarità dei soli click; `LuckReveal` inviato solo al momento giusto; accelerazione fluida fino al punto deciso; evento nella schermata finale. Comando di prova, solo in Studio, per forzare un evento.
- **Finito quando:** una tabella mostra quanto spesso scatta ogni evento per giocatori scarsi, medi e bravi; in una simulazione di almeno un milione di corse FINE DEL MONDO esce circa 1 volta su 1000 con tutti i cambi azzeccati e mai se ne manca uno; ogni evento chiede la sua bravura minima; ogni evento porta almeno alla distanza normale; gli eventi rari vanno più lontano con auto migliori; FINE DEL MONDO arriva in fondo anche con la prima auto, gli altri no.
- **GDD:** 4.3, 5.1–5.4, 13.1 (punto 6) · **File:** `Shared/LuckConfig`, `RaceMath`, `RaceService`, `RaceController`, `UIController`, `tests/LuckTest`
- **Dopo:** 1.4

### [x] 1.6 Il click soddisfa
- **Vedrai:** ogni click ha un colpo visivo e sonoro. Il gioco, anche grigio, fa venire voglia di rifare una corsa.
- **Da fare:** rarità che rimbalza e conta veloce fino al nuovo valore, piccolo scossone, suono del click con nota che sale con la rarità, motore semplice legato ai giri. Regolare finestre dei click, durata delle marce e della corsa.
- **Finito quando:** è stato provato su PC e telefono emulato; l'autore ha fatto almeno venti corse e conferma che è divertente. Se non lo è, si resta qui.
- **GDD:** 1 (quattro sensazioni), 4.2, 11.3, 14 (fase 1) · **File:** `RaceMath`, `CarConfig`, `SoundController`, `VFXController`, `UIController`
- **Dopo:** 1.5
- **Serve l'autore:** giocare e dire che cosa non convince.

## Fase 2: Ciclo base

Si gioca in Solo, si guadagna, si compra, si torna.

### [x] 2.1 Monete e salvataggi
- **Vedrai:** ogni corsa dà monete, con il conteggio che sale. Esci, rientri e le ritrovi.
- **Da fare:** ProfileStore in `Vendor`; `DataService` con tutti i campi del GDD 13.7, salvataggio all'uscita, periodico e alla chiusura, protezione dalle sessioni doppie; `RewardConfig` con premio per distanza e premio degli eventi rari legato al livello dell'auto; `DataUpdate`; dettaglio delle monete a fine corsa.
- **Finito quando:** monete e corse restano dopo il riavvio; FINE DEL MONDO con la prima auto non basta a comprare le auto migliori; un errore di salvataggio non dà né toglie monete e viene registrato.
- **GDD:** 5.5, 9, 13.6, 13.7 · **File:** `Services/DataService`, `Vendor/ProfileStore`, `Shared/RewardConfig`, `RaceService`, `UIController`
- **Dopo:** 1.6
- **Serve l'autore:** pubblicare il place in privato e attivare l'accesso di Studio alle API.

### [x] 2.2 Il record da battere
- **Vedrai:** un cartello luminoso RECORD sulla strada nel tuo punto migliore. Lo superi: coriandoli, suono, "NUOVO RECORD!". A sinistra una barra mostra la mappa, te e il record.
- **Da fare:** record normale (livelli 0–2) e fortunato separati; cartello sul record normale; premio per il nuovo record; barra verticale della mappa.
- **Finito quando:** un evento raro aggiorna solo il record fortunato; il cartello è nel punto giusto dopo il riavvio; al primo ingresso non c'è un cartello a zero metri.
- **GDD:** 3 (Solo), 5.5, 9, 11.2 (record superato), 12 · **File:** `RaceService`, `DataService`, `MapStreamer`, `VFXController`, `UIController`
- **Dopo:** 2.1

### [x] 2.3 Il garage
- **Vedrai:** da VAI ALLA LOBBY arrivi in un piazzale con il garage: 12 auto su pedane, ti avvicini e clicchi per sceglierne una. Compri la seconda dopo circa 7–8 vittorie 1v1 (in Solo serve molto di più) e senti subito che va più lontano. Dall'auto in uso si apre il pannello con i tre potenziamenti.
- **Da fare:** quali eventi sono riservati a quali auto (GDD 5.3); le 12 auto in `CarConfig` con prezzo, velocità base e potenziale crescenti, per ora blocchi di colore e forma diversi; `ShopService` con `BuyCar` e `SelectCar`; piazzale semplice dietro il via con il garage, l'arco SOLO e il passaggio lobby–gara–lobby (anticipati dal punto 2.4 su richiesta dell'autore); un evento proprio per ogni Leggendaria; tre potenziamenti da 4 livelli per auto (`UpgradeConfig`, `BuyUpgrade`, `UpgradeController`).
- **Finito quando:** prezzo e possesso sono verificati dal server; due richieste rapide non fanno pagare due volte; ogni auto supera la precedente a parità di click, e al massimo dei potenziamenti supera di poco la successiva appena comprata; aggiungere un'auto di prova richiede solo configurazione e modello.
- **GDD:** 5.3, 8, 10, 13.6 · **File:** `Shared/CarConfig`, `Shared/UpgradeConfig`, `Shared/LuckConfig`, `Services/ShopService`, `Workspace/Lobby`, `LobbyController`, `GarageController`, `UpgradeController`, `CarRenderer`
- **Dopo:** 2.2

### [x] 2.4 La lobby
- **Vedrai:** nel piazzale del punto 2.3 trovi anche gli archi 1v1 e MULTIPLAYER e i pulsanti delle altre schermate.
- **Da fare:** ci sono già piazzale, garage, arco SOLO e passaggio lobby–gara–lobby (punto 2.3). Mancano: archi 1v1 e MULTIPLAYER con "Presto"; pulsanti ALBUM, MAPPA, IMPOSTAZIONI, spenti finché non esistono; code in `QueueService`; aspetto più curato.
- **Finito quando:** si gioca attraversando gli archi, senza pulsante GIOCA; dopo ogni gara personaggio, telecamera e comandi tornano normali; chi è in lobby non vede le auto delle gare altrui.
- **GDD:** 10 · **File:** `Workspace/Lobby`, `Services/QueueService`, `RaceController`, `CameraController`, `UIController`
- **Dopo:** 2.3

### [x] 2.5 Souvenir e Album
- **Vedrai:** ogni corsa ti lascia un oggetto della zona in cui ti sei fermato, a volte Oro o Arcobaleno. Nell'Album quelli mancanti sono sagome scure.
- **Da fare:** `SouvenirConfig` con un gruppo per ogni zona; estrazione sul server, con versioni rare più facili se i click sono precisi; doppioni trasformati in poche monete secondo l'auto; souvenir a fine corsa; Album per zona.
- **Finito quando:** ogni corsa con almeno un click dà un souvenir della zona giusta; senza click o uscendo non arriva nulla; i click precisi migliorano la versione; i test coprono probabilità e doppioni.
- **GDD:** 9.1, 5.3 · **File:** `Shared/SouvenirConfig`, `Services/AlbumService`, `RaceService`, `UIController`, `tests/SouvenirTest`
- **Dopo:** 2.4

### [x] 2.6 Vernici
- **Vedrai:** completi la pagina di una zona e sblocchi una vernice a tema, che puoi mettere su qualsiasi auto.
- **Da fare:** una vernice per zona in `SouvenirConfig`; sblocco automatico con annuncio; scelta della vernice nel garage, compreso il colore originale; `SelectPaint`.
- **Finito quando:** la vernice si vede in garage e in gara e resta dopo il riavvio; non cambia distanza o fortuna; una vernice non sbloccata è rifiutata dal server.
- **GDD:** 9.1, 13.5 · **File:** `SouvenirConfig`, `AlbumService`, `CarRenderer`, `UIController`
- **Dopo:** 2.5

### [x] 2.7 Mappa e prossimo traguardo
- **Vedrai:** apri MAPPA e vedi le zone raggiunte, le altre in ombra con "?". A fine corsa leggi "Ti mancano 40 metri alla Zona del Ghiaccio" o "Ancora 2 corse per Zigzag".
- **Da fare:** scoperta delle zone con premio unico, solo con una corsa normale; zone viste per fortuna mostrate ma con premio da conquistare; schermata mappa; scelta del solo traguardo più vicino tra zona, auto, record e Album.
- **Finito quando:** il premio di una zona arriva una volta sola; il traguardo mostrato è sempre vero e diverso da uno già raggiunto; funziona anche con tutte le auto comprate.
- **GDD:** 9, 9.3, 10 · **File:** `Shared/RewardConfig`, `RaceService`, `DataService`, `UIController`
- **Dopo:** 2.6

### [x] 2.8 Prima zona vera: Città al Neon
- **Vedrai:** la partenza non è più grigia: notte, palazzi storti, insegne, gru, tifosi. È il modello di stile per tutte le altre zone.
- **Da fare:** tutto ciò che elenca la "Ricetta di una zona" (fase 5), compresi i souvenir veri della zona. Modelli con il metodo di docs/MODELLI.md. Scrivere in AGENTS.md le misure usate e in docs/MODELLI.md ciò che si impara, così le altre zone sono coerenti.
- **Finito quando:** rispetta la ricetta; la strada resta leggibile alla massima velocità; l'autore approva lo stile.
- **GDD:** 6.2, 6.3, 7, 13.2 · **File:** `Assets/ZoneModules`, `ZoneConfig`, `MapStreamer`, `AGENTS.md`, `docs/MODELLI.md`
- **Dopo:** 2.7 · Parallelo a 2.9
- **Serve l'autore:** usare Vector, importare in Studio e approvare lo stile.

### [x] 2.9 Prima auto vera: Rusty
- **Vedrai:** guidi una vera utilitaria arrugginita con l'alettone di cartone, e al volante c'è il tuo avatar.
- **Da fare:** modello secondo le convenzioni di AGENTS.md; ruote che girano; copia visiva dell'avatar; due scie; un modo di muoversi suo; vernici applicabili; dettagli dei potenziamenti (GDD 8.1), mostrati da `CarRenderer` in garage e in gara secondo i livelli comprati. È la prova del metodo di docs/MODELLI.md: il modello lo costruisce solo Vector; ciò che si impara si scrive lì.
- **Finito quando:** rispetta la "Ricetta di un'auto" (fase 5); ogni livello comprato cambia un dettaglio visibile, in ogni combinazione; l'avatar appare anche con accessori ingombranti; nessun marchio o richiamo a personaggi esistenti; l'autore approva lo stile.
- **GDD:** 7, 8, 11.2 (scie), 13.1 (punto 7) · **File:** `Assets/Cars`, `CarConfig`, `CarRenderer`, `AGENTS.md`, `docs/MODELLI.md`
- **Dopo:** 2.7 · Parallelo a 2.8
- **Serve l'autore:** usare Vector, importare in Studio e approvare lo stile.

## Fase 3: PvP

### [x] 3.1 Uno contro uno
- **Vedrai:** due giocatori entrano nell'arco 1v1 e corrono affiancati. Vince chi arriva più lontano.
- **Da fare:** coda 1v1 con pannello e uscita dalla coda; corsie separate; auto avversaria calcolata dai click ricevuti; stesso semaforo per tutti; classifica finale, pareggio a pari metri interi; monete per vittoria e pareggio, niente per la sconfitta; disconnessione; RIGIOCA rimette in coda. Chi non parte guarda gli avversari per circa 5 secondi, poi sceglie se continuare a guardare o andare in lobby (GDD 4.1).
- **Finito quando:** chi non parte può scegliere e la gara degli altri non cambia; con due giocatori simulati entrambi vedono la stessa classifica e gli stessi metri; chi esce è ultimo e senza monete, l'altro finisce e vince; una vittoria paga più del Solo a pari distanza.
- **GDD:** 2, 3, 9, 13.1, 13.4 · **File:** `QueueService`, `RaceService`, `RaceController`, `CarRenderer`, `RewardConfig`, `UIController`
- **Dopo:** 2.8, 2.9

### [x] 3.2 Multiplayer
- **Vedrai:** un gruppo intero parte insieme, con tutti i giocatori sulla barra della mappa e una classifica completa. Se mancano giocatori, dopo circa 5 secondi corri contro le ombre.
- **Da fare:** minimo per partire, conto alla rovescia, partenza immediata a gruppo pieno; corsie per il numero massimo; premi solo per la prima metà della classifica (`RewardConfig.getResultFactor`); più gare insieme sulla stessa strada.
- **Aggiunta dell'autore:** dopo una breve attesa le ombre di altri giocatori riempiono i posti vuoti di 1v1 e Multiplayer; la loro forza dipende dalla serie di risultati (GDD 3).
- **Finito quando:** funziona con il minimo e con il massimo; due gare contemporanee non si vedono e non si disturbano; più disconnessioni non bloccano la gara.
- **GDD:** 3, 9, 13.1 (punto 4), 13.7, 15 · **File:** `QueueService`, `RaceService`, `GhostService`, `GhostRun`, `GhostConfig`, `CarRenderer`, `MapStreamer`, `RewardConfig`, `UIController`
- **Dopo:** 3.1
- **Serve l'autore:** numero massimo di giocatori per gara.

Il punto 3.3 (attese più intelligenti) è stato tolto dall'autore: lo sostituiscono le ombre del 3.2. I numeri degli altri punti non cambiano.

### [x] 3.4 Gare tra amici
- **Vedrai:** crei una gara privata, inviti chi vuoi e parti senza coda. C'è INVITA AMICI in lobby e a fine corsa.
- **Da fare:** `CreatePrivateRace` e `JoinPrivateRace`; elenco dei partecipanti e avvio; invito di Roblox; premio tra Solo e vittoria in coda, che cala contro la stessa persona.
- **Finito quando:** solo gli invitati entrano; se chi ha creato la gara esce, gli altri non restano bloccati; battere dieci volte la stessa persona rende sempre meno.
- **GDD:** 3 (amici), 9 · **File:** `QueueService`, `RaceService`, `RewardConfig`, `UIController`
- **Dopo:** 3.2

### [ ] 3.5 Rivincita e bonus amici
- **Vedrai:** a fine gara premi RIVINCITA e, se accettano tutti, si riparte subito. Con un amico nel server compare sempre la scritta del bonus monete.
- **Da fare:** `Rematch` con chi ha accettato e tempo massimo; bonus amici che segue entrate e uscite.
- **Finito quando:** se uno rifiuta o esce tutti ricevono un avviso e possono tornare in lobby; il bonus cambia solo le monete, mai distanza o fortuna.
- **GDD:** 3 (amici), 12 · **File:** `RaceService`, `RewardConfig`, `UIController`
- **Dopo:** 3.4

## Fase 4: Spettacolo

### [x] 4.1 Portali e atmosfera delle zone
- **Vedrai:** tra una zona e l'altra attraversi un portale gigante: cielo, luce e particelle cambiano e il nome della zona riempie lo schermo.
- **Da fare:** portale personalizzabile da `ZoneConfig`; passaggio rapido di cielo, illuminazione e particelle; precaricamento della zona successiva; archi nei punti importanti. Le zone ancora grigie ricevono almeno cielo e colori propri.
- **Finito quando:** nessuno scatto visibile al passaggio, anche a velocità da evento raro; il nome non copre contagiri e rarità; tornando in lobby l'atmosfera si ripristina.
- **GDD:** 6.1, 11.2 (cambio zona), 13.2 · **File:** `ZoneConfig`, `MapStreamer`, `VFXController`, `UIController`
- **Dopo:** 3.4

### [x] 4.2 Partenza e cambi spettacolari
- **Vedrai:** l'auto vibra e sbuffa in attesa, impenna con fiammate alla partenza precisa, tossisce fumo nero se bruciata. Ogni cambio ha la sua fiammata, quelli sbagliati fanno volare ingranaggi.
- **Da fare:** le righe della tabella 11.2 da "Attesa" a "Rarità che sale".
- **Finito quando:** ogni riga ha la sua animazione, visibile anche sulle auto avversarie; il contagiri resta sempre leggibile; gli effetti sono riutilizzati, non creati a ogni click.
- **GDD:** 11.2, 4.2 · **File:** `VFXController`, `Assets/VFX`, `CarRenderer`, `UIController`
- **Dopo:** 4.1

### [x] 4.3 Velocità, sorpassi e vittoria
- **Vedrai:** linee di velocità, scie che si allungano, un lampo quando superi qualcuno, il paracadute alla fine e i fuochi d'artificio se vinci.
- **Da fare:** le righe della tabella 11.2 "Alta velocità", "Sorpasso", "Record superato", "Fine tempo" e "Vittoria"; scie definitive, due per auto.
- **Finito quando:** ogni riga ha la sua animazione; la frenata è solo scenica e non cambia i metri; RIGIOCA si può premere subito.
- **GDD:** 11.2, 2 (regola 3), 12 · **File:** `VFXController`, `Assets/VFX`, `CarRenderer`, `UIController`
- **Dopo:** 4.2

### [x] 4.4 Telecamera da film
- **Vedrai:** giro attorno alle auto all'inizio, inquadratura bassa al semaforo, la telecamera che rincorre l'auto e la vista di lato all'arresto. Gli zoom out in corsa e il volo sulla mappa sono stati provati e tolti dall'autore.
- **Da fare:** tutte le righe della tabella 11.1 tranne "Momento fortuna" ed "Evento molto raro".
- **Finito quando:** nei test la telecamera resta dietro l'auto finché si può cliccare; il contagiri resta fisso; all'arresto un'auto accanto non copre la propria.
- **GDD:** 11.1 · **File:** `CameraController`, `CameraMotion`, `CameraConfig`, `UIController`
- **Dopo:** 4.3

### [x] 4.5 Suoni e musica
- **Vedrai:** (e sentirai) un motore diverso per auto, stacco netto ai cambi, musica in lobby e in ogni zona che sfuma ai portali.
- **Da fare:** motore legato al contagiri; suoni definitivi dei click con nota legata alla rarità; un suono per ogni livello di fortuna; musica per lobby e zone; volumi musica ed effetti separati; tutti gli id audio nella configurazione.
- **Finito quando:** nessun suono si accumula dopo molte corse; ogni audio ha la licenza annotata; se un audio non si carica il gioco continua.
- **GDD:** 11.3 · **File:** `SoundController`, `SoundConfig`, `MusicFade`, `ZoneConfig`, `CarConfig`, `LuckConfig`
- **Dopo:** 4.4
- **Serve l'autore:** scegliere o caricare gli audio che l'AI non può ottenere.

### [x] 4.6 Fortuna: Vento, Super Turbo, Mega Nitro
- **Vedrai:** il numero della rarità gira gigante sopra l'auto come in una slot cartoon, con primo piano e rallentatore. Poi parte una raffica, una fiammata o il Mega Nitro con le bombole che escono dal cofano.
- **Da fare:** numero che gira, con cifre che si aggiungono e suspense che cresce con la rarità; telecamera del momento fortuna; scene dei livelli 1, 2 e 3.
- **Finito quando:** le tre scene si distinguono senza leggere il testo; dopo il rallentatore l'auto è nella posizione ufficiale; tutti in gara vedono la scena; il livello 0 non annoia né dà una falsa vittoria.
- **GDD:** 5.4, 11.1, 11.2 · **File:** `VFXController`, `Assets/VFX`, `CameraController`, `RaceController`, `SoundController`
- **Dopo:** 4.5

### [x] 4.7 Fortuna: Razzo Impazzito e Portale Cosmico
- **Vedrai:** un razzo si aggancia all'auto e la fa rimbalzare tra le zone, oppure un portale la inghiotte in un tunnel di luce e la risputa lontanissimo. La telecamera resta sempre dietro l'auto.
- **Da fare:** scene dei livelli 4 e 5 con cielo che cambia e musica che si ferma; inseguimento ad altissima velocità, anche oltre i 15 secondi, senza mostrare la mappa intera; caricamento del dettaglio nel punto di arrivo.
- **Finito quando:** l'arrivo è già dettagliato quando l'auto ci arriva; in PvP gli altri guardano la scena e i risultati aspettano la fine; la distanza finale è quella del server.
- **GDD:** 5.4, 11.1, 11.2, 13.2 · **File:** come 4.6, più `MapStreamer`
- **Dopo:** 4.6

### [ ] 4.8 Il Vuoto Arcobaleno e la fine della mappa
- **Vedrai:** l'ultimo tratto è un luogo leggendario: strada che si dissolve nella luce, monumento finale e nomi di chi del server ci è arrivato.
- **Da fare:** zona secondo la ricetta (fase 5), con souvenir esclusivi; monumento; elenco dei nomi aggiornato dal server.
- **Finito quando:** rispetta la ricetta; i nomi compaiono per tutti i presenti; nessuno può superare la fine della strada.
- **GDD:** 6.2, 6.4, 9.1 · **File:** `Assets/ZoneModules`, `Assets/MapLOD`, `ZoneConfig`, `SouvenirConfig`, `RaceService`
- **Dopo:** 4.7

### [ ] 4.9 FINE DEL MONDO
- **Vedrai:** la scena più grande del gioco: il numero arriva a 1 su 1.000.000.000.000, silenzio, il cielo si spacca, l'auto decolla e attraversa tutte le zone fino al monumento. Tutto il server lo legge e riceve monete.
- **Da fare:** scena completa del GDD 5.4 con musica esclusiva; annuncio al server; titolo permanente visibile sul giocatore; pioggia di monete uguale per tutti; contatore salvato.
- **Finito quando:** funziona in Solo e in PvP, anche se capita a due giocatori insieme (vince chi è più lontano); chi è in gara riceve le monete senza essere disturbato; il titolo resta dopo il riavvio.
- **GDD:** 5.3, 5.4, 11.3 · **File:** `VFXController`, `CameraController`, `SoundController`, `RaceService`, `DataService`, `UIController`
- **Dopo:** 4.8

### [x] 4.10 Stile dell'interfaccia
- **Vedrai:** contagiri, pulsanti, lobby e fine corsa hanno tutti lo stesso stile, da cartone animato al neon come il resto del gioco.
- **Da fare:** scegliere lo stile con l'autore su poche varianti (colori, caratteri, pulsanti, riquadri, icone); metterlo in `UIElements`, così le schermate future lo usano da sole; applicarlo a tutte le schermate esistenti: semaforo, contagiri, rarità, barre della zona, code, inviti, garage, potenziamenti, vernici, Album, mappa delle zone e fine corsa. Cambia l'aspetto, non le regole né i testi.
- **Finito quando:** l'autore ha approvato lo stile; nessuna schermata usa ancora quello vecchio; niente si sovrappone su schermi larghi e su telefono; contagiri e zona verde si leggono almeno bene come prima; RIGIOCA resta il pulsante più grande e si preme subito.
- **GDD:** 12 · **File:** `UIElements`, `UIController`, `AlbumController`, `MapController`, `UpgradeController`, `PaintPicker`, `SouvenirTile`, `GarageController`, `FriendsController`, `RaceGauges`, `ZoneBars`, `PromptView`
- **Dopo:** 4.5 (anticipato dall'autore: i punti 4.6–4.9 usano già questo stile)

## Fase 5: Zone e auto

I modelli si creano con il metodo di docs/MODELLI.md: l'autore li costruisce tutti insieme e poi li importa tutti insieme.

**Ricetta di una zona.** Diversi moduli alternati; bordo strada, sfondo medio e lontano; un elemento gigante memorabile; elementi animati; **l'attrazione** che si muove quando arriva l'auto (GDD 6.3), con effetto e suono; cielo, luce, particelle e musica propri; portale d'ingresso; striscia in `MapLOD`; souvenir e vernice a tema con i loro modelli o icone. Oggetti vicini grandi e semplici, solo contenuti originali. **Finita quando** ci sono tutti, la si attraversa a velocità normale e da evento raro senza scatti né ripetizioni evidenti, e regge gli FPS del GDD 13.2. Gli oggetti secondari si ricavano prima dai modelli delle altre zone, trasformati in modo che non si riconoscano (docs/MODELLI.md).

**Ricetta di un'auto.** Modello secondo AGENTS.md con proporzioni esagerate; tema, scia, suono del motore, animazione di partenza e modo di muoversi propri; avatar al volante; vernici applicabili; anteprima nel garage; i 12 piccoli dettagli dei potenziamenti (GDD 8.1); il suo **modo di fermarsi** (GDD 8.2), costruito da Vector insieme all'auto. **Finita quando** ci sono tutti, si riconosce dalla sagoma e gli effetti dei punti 4.2, 4.3 e 4.6 partono dai punti giusti.

Per ogni zona i file sono `Assets/ZoneModules`, `Assets/ZoneAttractions`, `Assets/MapLOD`, `ZoneConfig`, `SouvenirConfig`; per ogni auto `Assets/Cars`, `Assets/Brakes`, `CarConfig`. **Una zona e un gruppo di auto si possono fare in parallelo**; due zone, o due gruppi di auto, uno alla volta. GDD: 6.2, 6.3, 7, 9.1 per le zone; 7, 8, 11.2 per le auto.

### [ ] 5.1 Spiaggia Tropicale
- **Vedrai:** sole, palme piegate, surf giganti, chioschi, onde, gabbiani e spruzzi.
- **Dopo:** 4.10 (anticipato dall'autore rispetto a 4.7–4.9)

### [ ] 5.2 Canyon del Deserto
- **Vedrai:** tramonto, archi di roccia sopra la strada, cactus, distributori, cisterne e polvere.
- **Dopo:** 5.1

### [ ] 5.3 Zona del Ghiaccio
- **Vedrai:** neve, aurora boreale, iceberg, igloo, pinguini, cristalli e stalattiti.
- **Dopo:** 5.2

### [ ] 5.4 Zona della Lava
- **Vedrai:** cielo scuro, vulcani, cascate di lava, ponti, geyser e braci.
- **Dopo:** 5.3

### [ ] 5.5 Mondo delle Caramelle
- **Vedrai:** lecca-lecca e ciambelle giganti, fiumi di cioccolato, nuvole di zucchero filato.
- **Dopo:** 5.4

### [ ] 5.6 Giungla dei Dinosauri
- **Vedrai:** piante enormi, templi, nebbia e dinosauri che ti corrono accanto.
- **Dopo:** 5.5

### [ ] 5.7 Abisso Sottomarino
- **Vedrai:** corri in un tunnel di vetro tra balene, relitti, meduse e bolle.
- **Dopo:** 5.6

### [ ] 5.8 Cyber Città
- **Vedrai:** ologrammi, droni, treni volanti, laser e pioggia digitale.
- **Dopo:** 5.7

### [ ] 5.9 Spazio
- **Vedrai:** strada trasparente tra pianeti vicini, asteroidi, astronavi e stazioni.
- **Dopo:** 5.8

### [x] 5.10 Auto iniziali: Bubble e Bassline
- **Vedrai:** una compatta tonda color gomma da masticare e una berlina con casse enormi che pulsano.
- **Da fare in più:** il primo modo di fermarsi con un modello. Creare `Assets/Brakes` (con `init.meta.json`), lo script che prepara il modello importato e il suo test; `CarRenderer` usa il modello dell'auto se c'è, altrimenti `CarParachute`.
- **Dopo:** 4.10 · anticipato dall'autore rispetto a 4.7–4.9

### [ ] 5.11 Auto medie: Zigzag, Neon Kitsune, Frostbite
- **Vedrai:** un coupé con fulmini, una sportiva con code di luce da volpe, un coupé di ghiaccio con scia di neve.
- **Dopo:** 5.10

### [ ] 5.12 Auto alte: Hothead, Sugar Rush, Raptor X
- **Vedrai:** una muscle car col motore fuori dal cofano, una spider di caramella, un fuoristrada-dinosauro.
- **Dopo:** 5.11

### [ ] 5.13 Auto leggendarie: Deep Drift, Glitch, Nova Prime
- **Eventi propri:** oltre alla ricetta, ogni Leggendaria ha la scena del suo evento (Onda Abissale, Errore di Sistema, Supernova: GDD 5.3 e 11.2). Regole e numeri ci sono già dal punto 2.3.
- **Vedrai:** un prototipo con le pinne, una hypercar che si scompone in pixel, un dragster-razzo con motore a stella.
- **Dopo:** 5.12

### [ ] 5.14 Attrazioni delle zone già fatte
- **Vedrai:** nella Città al Neon una gru sposta un'auto sopra la strada; nella Spiaggia un granchio sul surf cavalca un'onda. Partono quando arrivi tu.
- **Da fare:** l'attrazione (GDD 6.3) di Città al Neon e Spiaggia Tropicale, nate prima di questa regola; il loro movimento in `AttractionMath`; effetto e suono propri; toglierle dalle eccezioni in `tests/AttractionMathTest.luau`. Anche il paesaggio che scorre piano, con i giganti del tema (`horizon`, GDD 6.3).
- **Finito quando:** ogni zona con i suoi moduli ha l'attrazione; si vede bene a velocità normale e da evento raro; la strada resta libera e leggibile.
- **GDD:** 6.3 · **File:** `Assets/ZoneAttractions`, `ZoneConfig`, `AttractionMath`, `SoundConfig`
- **Dopo:** 5.10

## Fase 6: Lobby viva e motivi per tornare

### [ ] 6.1 Il raduno notturno
- **Vedrai:** la lobby diventa un vero raduno di tuner, con la Città al Neon davanti. Compri un'auto: il telo vola via tra riflettori e coriandoli.
- **Da fare:** aspetto definitivo di piazzale, archi e garage con le sue pedane; animazione d'acquisto; posti già pronti per podio, maxischermo, modellino e Box.
- **Finito quando:** ogni area si riconosce da lontano; un nuovo arrivato vede subito dove giocare; la lobby regge gli FPS su telefono.
- **GDD:** 7, 10, 11.2 (acquisto auto) · **File:** `Workspace/Lobby`, `VFXController`, `UIController`
- **Dopo:** 5.9, 5.13

### [ ] 6.2 Classifiche e podio
- **Vedrai:** le statue dei migliori sul podio e tre classifiche: record, vittorie, Fortunati.
- **Da fare:** `LeaderboardService` con classifiche globali aggiornate a intervalli; statue con l'avatar dei primi per record normale.
- **Finito quando:** il record fortunato non entra nella classifica normale; se il servizio non risponde resta l'ultima classifica valida; i limiti di richieste sono rispettati.
- **GDD:** 9, 10 · **File:** `Services/LeaderboardService`, `Workspace/Lobby`, `UIController`
- **Dopo:** 6.1

### [ ] 6.3 Maxischermo e modellino della mappa
- **Vedrai:** dalla lobby segui la gara in corso vista dall'alto. Il modellino mostra le tue zone, con le altre in ombra e un punto di luce misterioso in fondo.
- **Da fare:** maxischermo con segnalini dei giocatori e scelta della gara se ce n'è più di una; modellino diverso per ogni giocatore.
- **Finito quando:** i segnalini corrispondono alla gara vera; il maxischermo non rivela la fortuna in anticipo; senza gare mostra qualcosa di utile.
- **GDD:** 10 · **File:** `Workspace/Lobby`, `RaceService`, `UIController`
- **Dopo:** 6.2

### [ ] 6.4 Il Box
- **Vedrai:** le tue auto esposte nel tuo Box. Rientri dopo ore: "I tifosi ti hanno lasciato X monete!" e premi RITIRA.
- **Da fare:** `BoxService` con guadagno per auto possedute, limite massimo e orario del server; esposizione di auto e Album; `ClaimReward`.
- **Finito quando:** cambiare l'ora del PC non serve; due ritiri rapidi pagano una volta; nei test correre rende molto più del Box a parità di tempo.
- **GDD:** 9.2, 10, 13.6 · **File:** `Services/BoxService`, `RewardConfig`, `Workspace/Lobby`, `UIController`, `tests/EconomyTest`
- **Dopo:** 6.3

### [ ] 6.5 Missioni e regalo giornaliero
- **Vedrai:** ogni giorno poche missioni semplici con barra di avanzamento e un regalo che cresce con i giorni giocati.
- **Da fare:** `MissionConfig` e `MissionService`; cambio del giorno con l'orario del server; regalo che non si azzera saltando un giorno; ritiro con `ClaimReward`.
- **Finito quando:** nessuna missione richiede fortuna; esiste sempre un'alternativa per chi gioca da solo; premi ritirabili una volta sola; il cambio di giorno durante una corsa non perde progressi.
- **GDD:** 9.3 · **File:** `Shared/MissionConfig`, `Services/MissionService`, `UIController`, `tests/MissionTest`
- **Dopo:** 6.4

### [ ] 6.6 Notte del Raduno
- **Vedrai:** un conto alla rovescia sul maxischermo. All'ora fissata la lobby va in festa, con più monete e souvenir speciali.
- **Da fare:** `EventConfig` e `ServerEventService`; appuntamento settimanale uguale in tutti i server; versione speciale dei souvenir, anche nell'Album; comando di prova solo in Studio.
- **Finito quando:** due server partono allo stesso istante; chi entra a metà vede la festa; le probabilità della fortuna non cambiano.
- **GDD:** 10.1 · **File:** `Shared/EventConfig`, `Services/ServerEventService`, `AlbumService`, `RewardConfig`, `Workspace/Lobby`, `UIController`
- **Dopo:** 6.5
- **Serve l'autore:** giorno e ora dell'appuntamento.

### [ ] 6.7 Meteo a sorpresa
- **Vedrai:** ogni tanto una zona cambia per qualche minuto: tempesta di neve, eruzione, pioggia di meteore. I suoi souvenir hanno una versione a tema.
- **Da fare:** almeno tre meteo da configurazione, annuncio in lobby e in gara, effetti sulla zona, versioni a tema nell'Album.
- **Finito quando:** tutti nel server vedono lo stesso meteo; non copre strada e contagiri; un meteo si aggiunge solo da configurazione ed effetto; fortuna e distanza non cambiano.
- **GDD:** 10.1 · **File:** `EventConfig`, `ServerEventService`, `AlbumService`, `VFXController`, `UIController`
- **Dopo:** 6.6

### [ ] 6.8 I primi minuti
- **Vedrai:** un giocatore nuovo entra e in pochi secondi sta già cliccando, guidato da "CLICCA ORA!". Finisce con il primo souvenir nell'Album.
- **Da fare:** corsa guidata con contagiri più lento, che spiega partenza e rarità (più il numero è grande, meglio è), premio e souvenir fissi, senza eventi rari né record; arrivo in lobby; missioni, Box e amici mostrati uno alla volta nelle corse successive.
- **Finito quando:** il primo click arriva entro pochi secondi dall'ingresso; la seconda auto si compra dopo circa 7–8 vittorie 1v1; chi esce a metà la ritrova; chi l'ha finita non la rivede.
- **GDD:** 10 (primo accesso, primi minuti) · **File:** `RaceService`, `DataService`, `RaceController`, `UIController`
- **Dopo:** 6.7

## Fase 7: Container

Casse da trasporto che contengono un'auto intera. "Container" è un nome provvisorio: il Box è già il posto delle auto esposte (6.4).

### [ ] 7.1 I container a monete
- **Vedrai:** in lobby una fila di container. Ti avvicini a uno e, prima di pagare, leggi quali auto può contenere e la percentuale di ognuna. Lo compri con le monete e ricevi un'auto; se l'avevi già, ricevi monete.
- **Da fare:** `ContainerConfig` con prezzo, auto e probabilità di ogni container; `ContainerService` che controlla, paga, estrae e salva in un colpo solo; schermata con auto, percentuali e auto già possedute; doppioni secondo il GDD 9.4; remote `OpenContainer`, da aggiungere al GDD 13.5; acquisto tenendo premuto.
- **Finito quando:** le percentuali mostrate sono quelle usate dal server e sommano a 100; nei test ottenere un'auto precisa da un container costa in media più che comprarla nel garage, e nessun doppione rende quanto il container; due richieste rapide pagano e aprono una volta sola; un container si aggiunge solo da configurazione.
- **GDD:** 8, 9, 9.4, 13.6, 13.7 · **File:** `Shared/ContainerConfig`, `Services/ContainerService`, `Controllers/ContainerController`, `Texts`, `Workspace/Lobby`, `tests/ContainerTest`
- **Dopo:** 6.8
- **Serve l'autore:** decidere quali auto vanno in quali container.

### [ ] 7.2 L'apertura
- **Vedrai:** il container trema, la luce che esce dalle fessure prende il colore della fascia, le porte si spalancano e tra fumo e riflettori appare la nuova auto con il suo nome.
- **Da fare:** scena di apertura con telecamera, suoni ed effetti, più ricca per le fasce alte; finale diverso per il doppione, che mostra le monete ricevute; pulsanti USA SUBITO e CONTINUA; un click salta la scena.
- **Finito quando:** l'auto mostrata è sempre quella data dal server; uscire a metà scena non fa perdere né l'auto né il doppione; ogni fascia si riconosce anche senza colori; la scena regge gli FPS su telefono.
- **GDD:** 9.4, 11.1, 11.2, 11.3 · **File:** `ContainerController`, `CameraController`, `VFXController`, `SoundController`, `Assets/VFX`
- **Dopo:** 7.1

### [ ] 7.3 I container in Robux
- **Vedrai:** gli stessi container si possono comprare anche in Robux, con il prezzo scritto accanto a quello in monete. Dove la legge non lo permette, il pulsante Robux non c'è.
- **Da fare:** un prodotto Roblox per container, consegna dal server con ricevuta salvata, prezzo letto da Roblox; regole Roblox sugli oggetti casuali a pagamento, da rileggere all'inizio perché cambiano: auto e percentuali visibili prima dell'acquisto, pulsante nascosto e richiesta rifiutata a chi ha `ArePaidRandomItemsRestricted`.
- **Finito quando:** nelle prove un acquisto dà un solo container anche se la ricevuta arriva due volte o il giocatore esce subito; un acquisto non salvato viene consegnato al rientro; un giocatore con restrizioni non può comprarlo in Robux, ma può usare le monete.
- **GDD:** 9.4, 13.6, 13.7, 14 · **File:** `ContainerService`, `ContainerConfig`, `DataService`, `PlayerData`, `ContainerController`
- **Dopo:** 7.2
- **Serve l'autore:** creare i prodotti nella pagina Creator di Roblox e decidere i prezzi in Robux.

## Fase 8: Pubblicazione

### [ ] 8.1 Impostazioni e accessibilità
- **Vedrai:** IMPOSTAZIONI con volume di musica ed effetti, riduzione di tremolio, lampi e zoom, e qualità grafica.
- **Da fare:** scelte salvate e applicate subito; remote per salvarle, da aggiungere al GDD 13.5; qualità Auto, Alta e Bassa.
- **Finito quando:** ogni opzione ha effetto senza riavvio e resta salvata; con il movimento ridotto tutte le scene si capiscono ancora; le rarità si riconoscono senza colori.
- **GDD:** 12, 13.7 · **File:** `UIController`, `SoundController`, `CameraController`, `VFXController`, `DataService`
- **Dopo:** 7.3

### [ ] 8.2 Telefono e controller
- **Vedrai:** tutto il gioco, menu compresi, si usa bene con il pollice o con il controller.
- **Da fare:** ogni schermata dentro l'area sicura, con testi e pulsanti grandi; selezione con il controller in tutti i menu; i tocchi sui pulsanti non contano come click di gara.
- **Finito quando:** il percorso ingresso → corsa → acquisto → Album → PvP è completato su telefono piccolo, tablet e solo controller.
- **GDD:** 4, 12, 15 · **File:** `UIController`, `InputController`
- **Dopo:** 8.1

### [ ] 8.3 Gioco fluido
- **Vedrai:** corse senza scatti anche su un telefono medio e con molti giocatori.
- **Da fare:** misurare FPS e memoria in ogni zona, negli zoom, negli eventi rari e in lobby; correggere i casi peggiori; qualità Bassa con meno particelle e sfondi.
- **Finito quando:** 60 FPS su PC e almeno 30 su telefono medio, con misure prima e dopo in LEARNINGS; un'ora di gioco non fa crescere la memoria senza fine.
- **GDD:** 13.2 · **File:** `MapStreamer`, `VFXController`, `CarRenderer`, `Assets`
- **Dopo:** 8.2
- **Serve l'autore:** provare su un telefono vero.

### [ ] 8.4 Statistiche e protezione
- **Vedrai:** nella pagina Creator di Roblox i grafici di chi entra, clicca, compra e torna. Un elenco segnala i giocatori sospetti.
- **Da fare:** `MetricsService` con tutte le misure del GDD 13.8; segnalazione di chi ha click esatti quasi identici per molte corse; prova di ogni remote con dati falsi, ripetuti e troppo frequenti.
- **Finito quando:** ogni passaggio iniziale arriva nelle statistiche; nessun remote permette di ottenere monete, distanza, auto o premi; la segnalazione non punisce da sola nessuno.
- **GDD:** 13.6, 13.8 · **File:** `Services/MetricsService`, tutti i Service con remote
- **Dopo:** 8.3

### [ ] 8.5 Nomi definitivi
- **Vedrai:** gioco, auto, zone, souvenir, vernici, eventi, container e modalità hanno il loro nome vero, uguale in ogni schermata.
- **Da fare:** elenco di tutti i nomi attuali con due o tre proposte ciascuno, in italiano e in inglese, da far scegliere all'autore; controllo che siano originali, facili da leggere e accettati dal filtro dei testi di Roblox; nomi scelti in `Texts` e nel GDD. Gli id si cambiano qui, con i loro modelli, o mai più: dopo la pubblicazione restano fissi.
- **Finito quando:** l'autore ha approvato ogni nome nelle due lingue; nessun nome provvisorio resta in `Texts` o nel GDD; un test conferma che ogni auto, zona, souvenir, evento e container ha un nome.
- **GDD:** 5.2, 6.2, 8, 9.1, 9.4, 16 · **File:** `Shared/Texts`, `docs/GDD.md`, `tests/TextsTest`; i `*Config` e gli `Assets` solo se cambia un id
- **Dopo:** 8.4
- **Serve l'autore:** scegliere i nomi, compreso quello del gioco.

### [ ] 8.6 Gioco in inglese
- **Vedrai:** cambi lingua dell'account e tutto il gioco è in inglese, senza parole tagliate.
- **Da fare:** traduzione completa in `Texts` con i nomi scelti in 8.5, scelta automatica della lingua, controllo di ogni schermata.
- **Finito quando:** un test conferma che ogni testo esiste nelle due lingue; nessun testo per i giocatori è fuori da `Texts`; una lingua non prevista usa l'inglese.
- **GDD:** 12 (lingua) · **File:** `Shared/Texts`, `UIController`, `tests/TextsTest`
- **Dopo:** 8.5

### [ ] 8.7 Bilanciamento
- **Vedrai:** la progressione scorre: prime auto subito, poi attese che crescono, e ogni auto avvicina una zona nuova.
- **Da fare:** simulazione di giocatori scarsi, medi e bravi fino all'ultima auto; tabella con corse per auto, zone raggiunte, peso della fortuna, rarità tipiche e frequenza vera di ogni evento, resa di Solo, PvP, Box e container; regolazione dei `*Config`.
- **Finito quando:** le regole del GDD 5.1, 8 e 9 sono verificate dai test; l'abilità premia nel lungo periodo ma la singola gara resta incerta; l'autore approva la tabella e i valori non sono più "provvisori".
- **GDD:** 5, 8, 9 · **File:** tutti i `*Config`, `tests/EconomyTest`
- **Dopo:** 8.6
- **Serve l'autore:** approvare i ritmi.

### [ ] 8.8 Prova con giocatori veri
- **Vedrai:** amici e tester giocano il gioco completo, e i problemi trovati spariscono.
- **Da fare:** eseguire e spuntare l'intera lista del GDD 15; preparare una breve scheda di domande per i tester; correggere i bug e il punto in cui escono più persone.
- **Finito quando:** tutte le voci del GDD 15 sono verificate con una prova indicata; nessun bug grave aperto; i tester nuovi capiscono il gioco senza spiegazioni.
- **GDD:** 13.8, 14, 15 · **File:** dove servono le correzioni
- **Dopo:** 8.7
- **Serve l'autore:** trovare i tester e raccogliere le risposte.

### [ ] 8.9 Pronto per il lancio
- **Vedrai:** la pagina del gioco con nome, icona, copertina e descrizione, più i primi aggiornamenti già pronti da pubblicare.
- **Da fare:** testi della pagina in due lingue; idea chiara per icona e copertina (auto minuscola, strada infinita, fine luminosa); almeno due aggiornamenti piccoli in pull request separate; procedura di pubblicazione e di ritorno alla versione precedente.
- **Finito quando:** nome e immagini mostrano il gioco vero; gli aggiornamenti passano i controlli e cambiano solo configurazione e modelli; l'autore ha pubblicato.
- **GDD:** 14 · **File:** `docs/`, configurazioni e modelli degli aggiornamenti
- **Dopo:** 8.8
- **Serve l'autore:** questionario sui contenuti di Roblox, immagini finali, pubblicazione.

## Dopo il lancio

Aggiornamenti piccoli e regolari, uno per pull request: un'auto, una zona, una pagina dell'Album o un meteo.

Da decidere con l'autore, non iniziare senza richiesta (GDD 14 e 16): fantasmi del proprio record, avversari bot, livree, altri acquisti in Robux, rinascita.

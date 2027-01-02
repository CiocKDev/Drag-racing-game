# DRAG RACING ROBLOX: Game Design Document

> Nome provvisorio: **Drag a Car!** · Versione documento: 2.1 · Piattaforma: Roblox (PC, mobile, console)

## 0. Istruzioni per l'AI che legge questo file

Questo file è la fonte di verità del progetto. Per un punto della ROADMAP bastano le sezioni che cita, raccolte da `scripts/punto.sh`: non serve leggerlo tutto.

- **[R]** = richiesto dall'autore. Non modificarlo senza il suo permesso.
- **[P]** = proposta di design per riempire un vuoto. Usala come punto di partenza; l'autore può cambiarla.
- **[N]** = novità della versione 2.1, ricavata dall'analisi dei giochi Roblox popolari (sezione 17). Vale come una [P]: l'autore può cambiarla o toglierla.
- Se una richiesta dell'autore in chat contraddice il file, vale la chat: segnala la differenza.
- **[R] I numeri non sono fissati**, soprattutto quelli di zone e auto (quantità, lunghezze, velocità, prezzi). Il file descrive relazioni e sensazioni. Quando servono valori per il codice, proponi valori di prova, dichiarali provvisori e mettili nei moduli di configurazione, mai sparsi nel codice.
- **Numeri decisi:** l'evento più raro capita davvero a circa **1 corsa su 1000 tra quelle con tutti i cambi azzeccati**, ma sullo schermo si legge **1 su 1.000.000.000.000**. La rarità mostrata è scenica (sezione 4.3) e parte da **1 su 2**.
- Aggiungere, togliere o riordinare auto, zone ed eventi deve richiedere solo una modifica alla configurazione.
- Non aggiungere sistemi non descritti qui (pet, rebirth, clan, officina...) senza chiedere.
- Scrivi codice in **Luau**, con i nomi di cartelle, moduli e remote della sezione 13.
- L'autore preferisce risposte brevi, in italiano. Quando dai codice, di' sempre in quale script e cartella va.

## 1. Il gioco in breve

Gioco di drag racing cartoon con **un solo tasto**. Il giocatore parte al verde e cambia marcia al momento giusto. **Vince chi arriva più lontano**, non chi taglia un traguardo. Con le monete si comprano auto più potenti, che portano in zone nuove e sempre più spettacolari. In ogni corsa, però, un evento fortunato può ribaltare tutto e, molto raramente, portare in fondo alla mappa chi azzecca tutti i cambi, **con qualsiasi auto**.

**Riferimento di genere [R]:** i giochi Roblox "Throw a ...": un'azione semplice basata sul tempismo, un lancio spettacolare, una distanza, monete, potenziamento, si ripete. Qui il "lancio" è la corsa dell'auto.

**Ciclo di gioco (breve, sotto il minuto):**

Lobby → scelta modalità → semaforo → partenza → cambi marcia → momento fortuna → stop → distanza, monete e souvenir **[N]** → nuova auto → si riparte

**Le quattro sensazioni da dare:**

1. *"Ho cliccato perfetto!"*: ogni click ha una risposta visiva e sonora forte.
2. *"Guarda quanto sono arrivato lontano!"*: velocità, zone che cambiano, corse folli degli eventi rari.
3. *"E se stavolta capita a me?"*: ogni corsa può essere quella dell'evento rarissimo.
4. *"Ancora una!"*: gare brevi, record vicino, prossima auto quasi comprabile.

## 2. Regole fondamentali

1. **[R]** Un unico tasto per tutto: partenza e cambi marcia.
2. **[R]** Vince chi percorre più distanza, non chi arriva primo.
3. **[R]** La corsa dura 15 secondi, uguali per tutti; il valore potrà cambiare con i test. **L'animazione di qualsiasi evento fortunato può finire oltre i 15 secondi**: in quel caso la distanza valida è quella alla fine della scena. Altrimenti è quella allo scadere; la frenata finale è solo scenica. *(Interpretazione di "chi arriva più lontano in tot", ancora da confermare.)*
4. **[R]** Le auto non si toccano mai: ognuna ha la sua corsia, separata ma vicina alle altre.
5. **[R]** La distanza dipende da auto, tempismo e fortuna. **La fortuna ha un peso importante.**
6. **[R]** Esistono eventi molto rari che portano molto lontano. Quanto lontano dipende dall'auto, **tranne per l'evento più raro**, che porta sempre alla fine o quasi della mappa.
7. **[R]** La strada è un unico rettilineo lunghissimo, diviso in zone a tema.
8. **[P]** Non si sterza, non si frena, non ci si schianta. Un click sbagliato rallenta, non elimina. Unica eccezione **[R]**: la partenza mancata (sezione 4.1).

## 3. Modalità

| Modalità | Giocatori | Obiettivo |
|---|---|---|
| **Solo [R]** | 1 | Battere il proprio record di distanza |
| **PvP 1v1 [R]** | 2 | Arrivare più lontano dell'avversario |
| **Multiplayer [R]** | Piccolo gruppo | Classifica in base alla distanza |

### Solo
- Parte subito, senza attesa.
- Sulla strada c'è un **cartello luminoso "RECORD"** nel punto massimo raggiunto. Superarlo fa scattare coriandoli, suono e scritta "NUOVO RECORD!".
- **[P]** Il cartello segue il record normale, non quello fortunato (sezione 5.5).

### PvP e Multiplayer [P]
- Ci si mette in coda da un pannello o da una pedana della lobby. Gli avversari sono nello stesso server.
- **[R] Abbinamento:** i giocatori veri si incontrano in ordine di arrivo, qualunque auto abbiano. Solo le ombre si scelgono in base alla forza.
- **Multiplayer:** **[R]** al massimo 5 giocatori, uno per corsia. Raggiunto un minimo di giocatori (per ora 3) parte un breve conto alla rovescia (per ora 5 secondi); a gruppo pieno si parte subito. Se si scende sotto il minimo il conto si ferma. Le ombre contano per il minimo.
- **[R] Ombre:** se dopo circa 5 secondi mancano giocatori veri, i posti vuoti li prendono le **ombre**, cioè corse già fatte da altri giocatori, anche in Solo. In gara, sulla mappa e in classifica sono uguali ai giocatori veri e una vittoria paga lo stesso. Mai la corsa di chi è nello stesso server, mai corse con un evento raro.
- **[R] Forza delle ombre:** dipende dalla serie. Chi perde di fila trova auto e corse peggiori, chi vince di fila migliori; le prime gare di un nuovo giocatore sono facili. Nel Multiplayer "vincere" qui vuol dire arrivare a un posto che paga. **[P]** I metri cercati vanno dal 50% (3 sconfitte) al 140% (3 vittorie) di quelli che il giocatore fa di solito: numeri in `GhostConfig`.
- Se non c'è un'ombra adatta si aspetta un giocatore vero, come prima.
- Chi si disconnette è ultimo e non riceve monete. Se resta un solo giocatore, finisce la corsa e vince.
- A pari metri (arrotondati all'intero) è pareggio.
- Rarità ed eventi valgono anche qui, con la stessa fortuna per tutti: anche chi ha l'auto peggiore può vincere.

### Giocare con gli amici [N]
- **Gara tra amici:** dalla lobby si apre una gara privata con chi si vuole, senza coda. Pulsante **INVITA AMICI** nella lobby e a fine corsa.
- **Bonus amici:** piccolo aumento delle monete quando c'è un amico nello stesso server, indicato da una scritta sempre visibile. Non cambia mai distanza o fortuna.
- **RIVINCITA:** a fine gara, se tutti accettano, si riparte subito con gli stessi avversari.
- Vincere una gara tra amici rende più del Solo ma meno di una vittoria in coda. Il premio cala se si batte sempre la stessa persona, per evitare vittorie concordate.

## 4. Il sistema a un tasto

**Input:** `Spazio` o click sinistro (PC), tocco in qualsiasi punto dello schermo (mobile), `A` o `R2` (controller). Dopo ogni click valido c'è un brevissimo blocco, per evitare i doppi tocchi.

In una corsa si **tiene premuto fino al verde per partire**, poi si clicca **una volta per ogni cambio marcia**. I cambi devono essere pochi: abbastanza da creare ritmo, non da stancare.

### 4.1 Partenza
**[R]** Partenza in stile Mario Kart: durante il semaforo si **preme e si tiene premuto** per caricare il motore. Al verde l'auto di chi sta tenendo premuto parte da sola. Il giocatore decide **solo quando iniziare a premere**: il rilascio dopo il verde non conta.

Semaforo da drag race: luci gialle a ritmo costante, poi il verde. Una barra mostra la carica e la zona buona **[P]**.

- **[R]** Più la carica è vicina a quella ideale, più è alta la rarità di partenza (sezione 4.3). Carica troppo corta = di solito auto più lenta.
- **[R]** Carica troppo lunga = "MOTORE BRUCIATO!", fumo dal cofano: l'auto non parte.
- **[R]** Chi al verde non sta tenendo premuto non parte. Chi lascia prima del verde non può riprovare.
- **[R]** Chi non parte fa 0 metri e non riceve eventi. In Solo la corsa finisce subito dopo. Contro altri si guarda la partenza degli avversari per circa 5 secondi, poi si sceglie se **continuare a guardare** o tornare in **LOBBY**.
- **[R]** Il momento esatto deve essere molto difficile da prendere. **[P]** Il momento ideale per premere cade tra due luci, così non basta seguire il ritmo del semaforo.
- Il cronometro parte al verde per tutti.

### 4.2 Cambio marcia
Un **contagiri** si riempie. Vicino alla fine c'è una zona verde: si clicca **una volta sola**, quando la lancetta è lì dentro. Le marce alte durano un po' più di quelle basse. **[R]** Si cambia fino a circa 3 secondi dalla fine: chi è in ritardo trova marce un po' più corte, così l'ultimo cambio non arriva mai più tardi. Dopo l'ultimo cambio i giri del motore ripartono da dov'erano e continuano a salire, più lentamente, fino alla fine: mai uno stacco verso il basso.

- **[R]** Non esistono giudizi (Perfect, Great, Good, Bad): ogni click cambia la **rarità** della corsa (sezione 4.3). Più è vicino al momento esatto, più la rarità sale; un click lontano la fa scendere.
- **[R]** Suono e colpo di telecamera distinguono il click sbagliato, quello buono e quello perfetto (fascia gialla al centro), senza scritte: sulla rarità conta solo la precisione.
- **[P]** La zona verde è esatta: dentro la rarità sale, fuori scende (salvo un colpo di fortuna). Il momento migliore è al centro.
- **[R]** Azzeccare un cambio (click nella zona verde) stringe la zona verde del successivo; sbagliarlo la allarga un po', e chi sbaglia tutto la vede crescere a ogni cambio. Gli effetti si sommano: azzeccare tutti i cambi è molto difficile. **[P]** La stretta totale è la stessa con poche o con molte marce, e sbagliare apposta non conviene mai.
- A fondo scala il motore batte sul limitatore; dopo poco la marcia cambia da sola e la rarità scende.
- Cliccare a raffica non deve mai convenire.
- Le finestre devono essere impegnative ma leali anche su telefono.

### 4.3 La rarità "1 su N" [R]
È il punteggio della corsa: un solo numero, per esempio **1 su 12.093**. Più N è grande, più è raro e più l'auto va veloce e lontano.

- La partenza dà il primo numero. Ogni cambio marcia lo rende più o meno raro. A fine corsa vale l'ultimo.
- **I numeri sono inventati:** servono a stupire, non sono probabilità vere. Si va da **1 su 2**, mai "1 su 1", a **1 su 1.000.000.000.000**, riservato a FINE DEL MONDO.
- Contano precisione e fortuna insieme. La fortuna è estratta a ogni corsa: anche un click non vicinissimo può, raramente, dare un numero enorme.
- **[P]** I numeri comuni restano piccoli, quelli rari diventano enormi. La spinta della precisione crolla appena ci si allontana dal momento esatto.
- **[P]** Il numero finale resta nella stessa scala anche con molti cambi: non deve bastare avere più marce per arrivare ai miliardi.
- **[P]** La fortuna di un cambio di solito non aggiunge nulla: in media un cambio per corsa è fortunato, rarissimamente moltissimo.
- **[P]** Il numero è colorato per fasce e resta visibile per tutta la corsa.

## 5. Distanza e fortuna

### 5.1 Come si forma la distanza

1. **Auto:** stabilisce il **potenziale**, cioè dove si arriva con una rarità di riferimento, tipica di una corsa molto precisa.
2. **Rarità:** unisce tempismo e fortuna (sezione 4.3). Sotto il riferimento si resta sotto il potenziale; sopra, lo si supera.

3. **[R] Velocità base:** ogni auto ha la sua, sempre più alta della precedente. È la velocità media che tiene anche chi sbaglia tutto: a parità di click un'auto più avanti è sempre più veloce.
4. **[R] Partenza e cambio marcia:** i km/h in più che danno una partenza riuscita e ogni cambio azzeccato. Le tre statistiche insieme fanno il potenziale: `(base + partenza + cambio × numero di cambi) × durata`. **[P]** Quanta parte se ne ottiene lo decide sempre la rarità unica della corsa; lo scatto al verde e a ogni cambio azzeccato si sente subito.

`distanza = distanza alla velocità base + (potenziale − distanza alla velocità base) × effetto della rarità`

**[P]** Oltre il riferimento l'effetto cresce della stessa quantità ogni volta che N si moltiplica per 10: numeri enormi premiano senza far esplodere le distanze. Sotto, invece, crolla in fretta.

**[R]** Una corsa quasi tutta sbagliata si ferma molto presto: con la prima auto, di solito, prima di 100 metri. Con almeno 4 cambi sbagliati su 5 la rarità ha un tetto molto basso, che la fortuna non può superare **[P]**. Chi guida bene va molto più lontano.

**[R] Progressione lenta.** La prima zona è lunga: con la prima auto uscirne è quasi impossibile, serve un evento. Con le auto più forti ci si resta solo sbagliando tutto: **[P]** alle Leggendarie basta un cambio azzeccato, perché chi ne azzecca almeno uno ha una rarità minima garantita. Così auto nuove e potenziamenti contano davvero.

**Equilibrio cercato:** l'abilità premia nel lungo periodo, ma la singola corsa resta incerta. Un numero fortunato deve poter ribaltare una gara tra giocatori vicini; uno rarissimo anche una gara che sembrava persa.

### 5.2 Scala degli eventi

**[R]** Non c'è un'estrazione separata a fine corsa: gli eventi scattano quando la rarità finale supera una soglia. Più la soglia è alta, più l'evento porta lontano.

| Livello | Evento | Soglia di rarità | Cambi azzeccati **[R]** | Dove porta | Dipende da |
|---|---|---|---|---|---|
| 0 | **Nessun evento** | Sotto la prima | Qualsiasi | Distanza normale | Auto e rarità |
| 1 | **Vento a favore** | 1 su 10.000.000 | Almeno 2 su 5 | Un po' oltre il normale | Auto e rarità |
| 2 | **Super Turbo** | 1 su 100.000.000 | Almeno 2 su 5 | Nettamente oltre il normale | Auto e rarità |
| 3 | **Mega Nitro** | 1 su 2.000.000.000 | Almeno 3 su 5 | Ben oltre il potenziale dell'auto | Soprattutto auto |
| 3+ | **Evento proprio** dell'auto Leggendaria **[R]** | 1 su 8.000.000.000 | Almeno 4 su 5 | Tra Mega Nitro e Razzo | Soprattutto auto |
| 4 | **Razzo Impazzito** | 1 su 40.000.000.000 | Almeno 4 su 5 | Molto lontano, più zone avanti | Soprattutto auto |
| 5 | **Portale Cosmico** | 1 su 400.000.000.000 | Tutti | Lontanissimo, in zone mai viste con quell'auto | Soprattutto auto |
| ★ | **FINE DEL MONDO** [R] | **1 su 1.000.000.000.000, solo con la scintilla** | **Tutti** | **La fine della mappa, o quasi** | **Non dall'auto** |

Nomi, numero e soglie dei livelli da 0 a 5 sono [P]. Le soglie sono numeri mostrati, regolate al punto 1.5 guardando quanto spesso scattano davvero: con la prima auto un giocatore medio ha un evento in circa 1 corsa su 20, uno molto preciso in circa 1 su 7.

**[R] La bravura apre gli eventi.** Un cambio è azzeccato se il click cade nella zona verde. Più cambi si azzeccano, più eventi diventano possibili; quelli sopra la propria fascia sono impossibili. Dentro ogni fascia, più un evento è potente, più è raro. Il numero della rarità rispetta la stessa regola: a ogni cambio sbagliato il suo tetto scende sotto la soglia del primo evento ormai impossibile. Le quote sono [P].

**[P] La scintilla.** I click da soli non superano mai la penultima fascia. Chi azzecca **tutti i cambi** ha una possibilità su 1000, uguale con ogni auto, che dopo l'ultimo cambio il numero schizzi a 1 su 1.000.000.000.000.

### 5.3 Regole degli eventi

- **[R]** Nei livelli rari la distanza **cresce con l'auto**: lo stesso Razzo Impazzito porta un'auto forte molto più avanti di una debole.
- **[R]** FINE DEL MONDO chiede tutti i cambi azzeccati ma ignora l'auto: anche con la prima si arriva nell'ultimo tratto della mappa. Il punto esatto varia un po' ogni volta, per far restare emozionante l'arrivo.
- **[R]** Alcuni eventi possono capitare solo da una certa fascia di auto (sezione 8) in su: MEGA NITRO dalla Media, RAZZO IMPAZZITO dalla Alta, PORTALE COSMICO solo con le Leggendarie. **[R]** Ogni Leggendaria ha anche un evento che capita solo a lei **[P: nomi e idee]**: ONDA ABISSALE (Deep Drift, un'onda gigante la porta avanti), ERRORE DI SISTEMA (Glitch, si scompone in pixel e riappare più lontano), SUPERNOVA (Nova Prime, il motore a stella esplode). Gli altri, FINE DEL MONDO compreso, capitano con tutte. Con le altre auto la rarità si ferma appena sotto l'evento che non possono avere.
- **[P]** Con le auto deboli, gli altri eventi non raggiungono la fine della mappa: quel traguardo deve restare speciale. Nella seconda metà della strada gli eventi rendono sempre meno: ci si avvicina alla fine senza raggiungerla, ma un'auto migliore va comunque più lontano.
- **[P]** Fortuna e scintilla hanno le stesse probabilità con ogni auto e modalità, tranne gli eventi riservati ad alcune auto. A parità di fortuna conta la precisione: alza la rarità e apre gli eventi più potenti.
- **[P]** Un evento non peggiora mai il risultato.
- **[R]** Chi non parte (sezione 4.1) non ha una rarità e non riceve eventi.
- **[P]** Se due avversari ottengono FINE DEL MONDO nella stessa gara, vince comunque chi arriva più lontano.
- **[N]** La fortuna non si vende e non si potenzia per un singolo giocatore.

### 5.4 Come si vive l'evento

Il momento fortuna arriva **dopo l'ultimo cambio marcia**, quando la rarità è definitiva. Da lì il giocatore non deve più cliccare e si gode la scena.

1. Il numero della rarità gira veloce sopra l'auto e si ferma sul valore finale.
2. Più l'evento è raro, più dura la suspense: il numero rallenta e aggiunge cifre, il cielo cambia, la musica si ferma.
3. Parte l'accelerazione, con animazioni diverse per ogni livello.

**FINE DEL MONDO** è la scena più spettacolare del gioco:

- silenzio, l'auto si carica di energia, il cielo si spacca;
- l'auto decolla e attraversa **tutte le zone**, con la telecamera sempre dietro di lei **[R]**;
- arrivo in fondo alla mappa con esplosione di colori;
- annuncio a tutto il server: "[nome] HA RAGGIUNTO LA FINE DEL MONDO!";
- titolo o distintivo permanente per il giocatore.
- **[N]** pioggia di monete per tutto il server: un piccolo regalo uguale per tutti, così la fortuna di uno diventa una festa per gli altri.

**[R]** La scena di **qualsiasi evento** può finire dopo i 15 secondi della corsa normale: sono rari, e si godono fino in fondo. La durata è `sceneSeconds` in `LuckConfig`; i risultati aspettano la fine. Gli avversari guardano quelle più spettacolari: è spettacolo anche per loro.

**[R]** Nessun evento mostra la mappa intera: la telecamera segue sempre l'auto, che va velocissima, e intanto succede qualcosa. **[P]** Con il Razzo Impazzito la strada scorre a migliaia di metri al secondo e l'auto rimbalza facendo avvitamenti, capriole e piroette. Dietro il Portale Cosmico c'è un tunnel di luce: l'auto corre sulle pareti, fa un giro completo e sfiora i pianeti, mentre gli anelli prendono il colore delle zone attraversate.

### 5.5 Record ed economia con gli eventi rari [P]

Senza queste due regole, un solo colpo di fortuna rovinerebbe la progressione:

- **Due record separati.** Il *record normale* conta le corse senza eventi rari (livelli 0-2, cioè sotto la soglia di Mega Nitro); il *record fortunato* tutte le altre. Altrimenti, dopo una FINE DEL MONDO, in Solo non ci sarebbe più nulla da battere.
- **Premio proporzionato.** Gli eventi rari danno un bel premio, ma legato al livello dell'auto e non a tutti i metri percorsi. Deve essere una festa, senza permettere di comprare subito le auto migliori.

## 6. Mappa

### 6.1 Struttura
- **[R]** Un rettilineo unico, lunghissimo, dettagliato e pieno di colori, diviso in zone.
- **Numero e lunghezza delle zone non sono fissati.** Le prime sono più corte e le successive si allungano, ma **[R]** già la prima è una meta da conquistare (sezione 5.1).
- La mappa deve essere molto più lunga di quanto si raggiunga con le prime auto. La fine deve sembrare quasi irraggiungibile.
- **[P]** Corsie parallele vicine, separate da uno spartitraffico basso a tema (neon, cordoli, fiori...). In Solo si usa una corsia centrale.
- Cartelli con la distanza a intervalli regolari e grandi archi nei punti importanti.
- Tra una zona e l'altra c'è un **portale gigante a tema**: attraversarlo cambia rapidamente cielo, luce, musica e particelle.

### 6.2 Idee per le zone

Elenco **aperto**: si possono aggiungere, togliere e riordinare. **[R]** Ghiaccio e lava devono esserci. L'ordine va dal quotidiano al fantastico.

| Zona | Colori | Elementi ai lati della strada | Atmosfera |
|---|---|---|---|
| **Città al Neon** | Viola, ciano, rosa | Palazzi storti, insegne, garage, tifosi, gru | Notte, riflessi, bassi |
| **Spiaggia Tropicale** | Turchese, giallo, corallo | Palme piegate, surf giganti, chioschi, onde | Sole, gabbiani, spruzzi |
| **Canyon del Deserto** | Arancio, rosso, sabbia | Archi di roccia, cactus, distributori, cisterne | Tramonto, polvere |
| **Zona del Ghiaccio [R]** | Azzurro, bianco, lilla | Iceberg, igloo, pinguini, cristalli, stalattiti | Neve, aurora boreale |
| **Zona della Lava [R]** | Rosso, arancio, nero | Vulcani, cascate di lava, ponti, geyser | Braci, cielo scuro |
| **Mondo delle Caramelle** | Rosa, menta, crema | Lecca-lecca, ciambelle, fiumi di cioccolato | Nuvole di zucchero filato |
| **Giungla dei Dinosauri** | Verde acido, marrone, giallo | Piante enormi, templi, dinosauri che corrono accanto | Nebbia, raggi di luce |
| **Abisso Sottomarino** | Blu, acqua, corallo neon | Tunnel di vetro, balene, relitti, meduse | Bolle, luce ondulata |
| **Cyber Città** | Magenta, verde lime, nero | Ologrammi, droni, treni volanti, laser | Pioggia digitale |
| **Spazio** | Blu notte, oro, viola | Pianeti vicini, asteroidi, astronavi, stazioni | Stelle, strada trasparente |
| **Vuoto Arcobaleno** (tratto finale) | Arcobaleno | Forme geometriche, prismi, moduli ripetuti | Bianco luminoso, coro |

### 6.3 Dettaglio di ogni zona
Per ogni zona servono:

- diversi moduli di strada, alternati per non far notare la ripetizione;
- più livelli di profondità: bordo strada, sfondo medio, sfondo lontano;
- almeno un **elemento gigante memorabile** (vulcano, balena, pianeta...);
- alcuni elementi animati;
- **[R]** una sola **attrazione**: un oggetto enorme che si muove sopra o accanto alla strada mentre passano i giocatori (sotto);
- cielo, illuminazione, particelle e musica propri.
- **[N]** un gruppo di souvenir a tema (sezione 9.1).

Gli oggetti vicini alla strada devono essere grandi e semplici: ad alta velocità i dettagli minuscoli non si vedono.

**[R] La zona si deve vedere bene anche ad altissima velocità.** Con gli eventi rari si passano le ultime zone a migliaia di metri al secondo, e ingrandire gli oggetti da solo non basta. **[P]** Quindi: pochi oggetti grandi e staccati sul bordo; gli stessi oggetti alti come palazzi poco più in là; e tutto ciò che sta oltre il bordo strada scorre al massimo a 220 m/s, come i fondali dei cartoni animati. Strada, cartelli e bordi vanno alla velocità vera, e fino a 100 m/s lo fa anche il paesaggio. I metri della corsa non cambiano.

**[R] L'attrazione della zona.** Ogni zona ne ha una, diversa da tutte le altre e legata al tema: chi passa deve ricordarsi la zona per quella.

- Fa un'azione completa e riconoscibile, con il suo effetto (spruzzi, scintille, fumo) e il suo suono: una gru che sposta un'auto, una balena che salta la strada. Dondolare o girare su sé stessi non basta.
- **Parte quando arriva l'auto**, non a caso: nessuno la perde. Chi si ferma lì vicino la vede ripetersi.
- **[P]** Torna più volte nella stessa zona, sempre uguale ma dal lato opposto. Scorre con il paesaggio, così si fa in tempo a vederla anche passando velocissimi. È lontana, davanti all'auto, e atterra in un posto libero, mai in mezzo ad altri oggetti.
- Non tocca mai l'auto, non copre contagiri e strada e non cambia la corsa: è solo spettacolo, e ognuno vede la sua.

| Zona | Attrazione **[P]** |
|---|---|
| Città al Neon | Una gru solleva un'auto e la sposta da un lato all'altro della strada |
| Spiaggia Tropicale | Un granchio gigante sul surf cavalca un'onda che attraversa la strada |
| Canyon del Deserto | Un treno a vapore corre su un ponte sospeso e salta il pezzo mancante |
| Zona del Ghiaccio | Un mammut di ghiaccio rompe un iceberg, che si apre al passaggio |
| Zona della Lava | Un drago di lava esce dal vulcano e vola sopra la strada |
| Mondo delle Caramelle | Una macchina gigante spara ciambelle che rotolano sopra la strada |
| Giungla dei Dinosauri | Un collolungo attraversa la strada: si passa sotto la sua pancia |
| Abisso Sottomarino | Un calamaro gigante abbraccia il tunnel di vetro con i tentacoli |
| Cyber Città | Un robot alto come un palazzo si trasforma e scavalca la strada |
| Spazio | Un'astronave enorme passa radente e scompare nell'iperspazio |
| Vuoto Arcobaleno | La balena celeste salta la strada da un lago di nuvole all'altro, girandosi su un fianco, e lascia un arcobaleno |

### 6.4 La fine della mappa
L'ultimo tratto è un luogo leggendario che quasi nessuno ha visto: strada che si dissolve nella luce, monumento finale, nomi dei giocatori del server che ci sono arrivati. Ci si arriva con FINE DEL MONDO oppure, a fine progressione, con le auto migliori, ottimi click e un evento raro.

**[P]** Nell'ultimo modulo c'è il monumento, e nessuna auto ci entra. Nei moduli prima, dove la strada si dissolve, cartelli sospesi elencano i presenti nel server che hanno finito almeno una corsa nell'ultima zona, in qualsiasi momento. FINE DEL MONDO si ferma sotto quei cartelli, con il monumento in vista.

**[R]** È la zona più vasta e ricca di dettagli, con l’orizzonte più lontano: deve sembrare davvero la fine della mappa. **[P]** Il paesaggio continua oltre i lati della strada, su un mare di nuvole, con montagne, isole volanti, pianeti e creature giganti. Il traguardo, un arcobaleno enorme con il monumento, si vede dall'inizio della zona e cresce avvicinandosi.

## 7. Stile grafico

- **[R]** Cartoon, ispirato al mondo dei tuner giapponesi e dell'animazione automobilistica (l'idea nasce dai tuner di *Cars*).
- **Forme:** proporzioni esagerate. Ruote grandi, carreggiata larga, muso basso, alettoni enormi, scarichi giganti.
- **Superfici:** colori pieni e saturi, vernice lucida, bordi morbidi, poche texture realistiche.
- **Tuning:** neon sotto la scocca, adesivi, fiamme, fulmini, cerchi colorati, cofani con turbo sporgente.
- **Personalità:** ogni auto ha un tema e un modo di muoversi (saltella, vibra, si impenna).
- **Luce:** contrasto forte, bagliori sui neon, ombre morbide.
- **Interfaccia:** testi grossi con contorno scuro, pulsanti arrotondati che rimbalzano, icone colorate.
- **Font:** `FredokaOne` o `LuckiestGuy`.

**Limite importante:** auto, nomi e loghi devono essere **originali**. Niente personaggi di *Cars*, niente occhi sul parabrezza e bocca sul paraurti che li ricordino, niente marchi di auto reali. Si riprende l'atmosfera, non i personaggi.

## 8. Auto

**Numero, velocità e prezzi non sono fissati.** Valgono queste regole:

- **[R]** Le auto si comprano con le monete o si trovano nei container (sezione 9.4). La prima è gratuita.
- Ogni auto ha un potenziale maggiore della precedente. Il salto deve notarsi subito.
- **[R]** La seconda si compra dopo circa 7–8 vittorie 1v1; poi l'attesa cresce. Le ultime devono essere molto difficili da sbloccare: le Leggendarie chiedono da circa 150 a oltre 400 vittorie ciascuna **[P]**.
- Ogni nuova auto dovrebbe avvicinare o far raggiungere una zona nuova. **[P]** Ogni auto ha circa un terzo di potenziale in più della precedente.
- Un'auto migliore porta più lontano anche con gli eventi rari, tranne FINE DEL MONDO.
- Ogni auto ha tema, scia, suono del motore e animazione di partenza propri.
- **[R]** Le auto si scelgono nel **garage della lobby**: ci si avvicina e si clicca. **[P]** Nello stesso posto quelle da comprare sono sagome scure con il prezzo: si comprano tenendo premuto, così non si spende per sbaglio. Comprare un'auto la sceglie anche.
- Il conducente è l'avatar del giocatore, visibile nell'auto.
- **[R] Potenziamenti:** velocità base, partenza e cambio marcia si potenziano fino a 4 volte ciascuno, con le stesse monete delle auto. Un'auto potenziata al massimo è leggermente più potente di quella dopo appena comprata. **[P]** Valgono solo per quell'auto; si comprano nel garage dall'auto in uso; ogni livello costa più del precedente e potenziare tutto costa circa il 60% dell'auto dopo.
- **[R] I potenziamenti si vedono:** ogni livello cambia un piccolo dettaglio dell'auto (tabella 8.1). Si fa con i modelli definitivi, non con quelli provvisori a blocchi.

**Idee, dalla più debole alla più forte (elenco aperto):**

| Fascia | Nome | Tema |
|---|---|---|
| Inizio | **Rusty** | Utilitaria arrugginita con alettone di cartone |
| Inizio | **Bubble** | Compatta tonda color gomma da masticare |
| Inizio | **Bassline** | Berlina con casse enormi che pulsano |
| Media | **Zigzag** | Coupé giallo con fulmini |
| Media | **Neon Kitsune** | Sportiva viola con code di luce da volpe |
| Media | **Frostbite** | Coupé di ghiaccio, scia di neve |
| Alta | **Hothead** | Muscle car con motore fuori dal cofano |
| Alta | **Sugar Rush** | Spider di caramella con ruote a ciambella |
| Alta | **Raptor X** | Fuoristrada-dinosauro a scaglie |
| Leggendaria | **Deep Drift** | Prototipo sottomarino con pinne |
| Leggendaria | **Glitch** | Hypercar digitale che si scompone in pixel |
| Leggendaria | **Nova Prime** | Dragster-razzo con motore a stella |

### 8.1 Aspetto dei potenziamenti

**[R]** Cambiamenti piccoli: l'auto resta riconoscibile e non sembra mai quella successiva. **[P]** Ogni statistica ha la sua zona dell'auto, così si capisce a colpo d'occhio che cosa è stato potenziato:

| Statistica | Zona | Livello 1 | Livello 2 | Livello 3 | Livello 4 |
|---|---|---|---|---|---|
| Velocità base | Carrozzeria e alettone | Piccolo spoiler | Minigonne laterali | Alettone più grande | Neon sotto la scocca |
| Partenza | Ruote posteriori e scarichi | Cerchi colorati | Gomme posteriori più larghe | Scarichi più grossi | Fiammella fissa dagli scarichi |
| Cambio marcia | Cofano e motore | Presa d'aria | Turbo sporgente | Tubi colorati | Motore che si illumina a ogni cambio azzeccato |

- **[P]** La tabella è la base: ogni auto la adatta al suo tema (Rusty aggiunge pezzi di cartone e nastro, Frostbite cristalli di ghiaccio).
- **[P]** I dettagli si sommano: un'auto al massimo li ha tutti e dodici. Le tre statistiche sono indipendenti, quindi ogni combinazione di livelli deve stare bene insieme.
- **[P]** Il dettaglio compare subito dopo l'acquisto, con un piccolo effetto. Si vede nel garage e in gara, anche dagli avversari.
- Sono solo estetici: i numeri vengono da `UpgradeConfig`. Le vernici non li coprono.

### 8.2 Il modo di fermarsi

**[R]** A fine corsa ogni auto si ferma con un oggetto suo, come il paracadute di Rusty ma pensato per quell'auto. Il modello lo costruisce Vector insieme a quello dell'auto.

**[R]** Abbinamenti:

| Zona a tema | Auto | Come si ferma |
|---|---|---|
| Città al Neon | Rusty (già fatto, 4.3) | Paracadute a spicchi |
| Spiaggia Tropicale | Bubble | Salvagente gigante che si gonfia dietro |
| Canyon del Deserto | Zigzag | Aquilone a forma di fulmine, teso dal vento |
| Zona del Ghiaccio | Frostbite | Ancora di ghiaccio che gratta l'asfalto |
| Zona della Lava | Hothead | Due retrorazzi che sputano fuoco in avanti |
| Mondo delle Caramelle | Sugar Rush | Gomma da masticare che si allunga e trattiene |
| Giungla dei Dinosauri | Raptor X | Coda con artigli che si pianta a terra |
| Abisso Sottomarino | Deep Drift | Medusa che si apre come un ombrello |
| Cyber Città | Glitch | Rete di pixel che si ricompone dietro l'auto |
| Spazio | Nova Prime | Vela solare dorata |
| Nessuna | Bassline | Cassa gigante che frena con un'onda di bassi |
| Nessuna | Neon Kitsune | Code di luce che si aprono a ventaglio |

- Finché un'auto non ha il suo, usa il paracadute.
- È solo scenico: tutti si fermano negli stessi tempi e i metri validi non cambiano (sezione 2, regola 3).
- Si vede anche sulle auto avversarie e non copre l'auto.

## 9. Monete e progressione

- Le monete dipendono dalla distanza raggiunta, con un moltiplicatore per modalità e risultato.
- **[R]** Vincere contro altri rende sempre più del Solo, a parità di distanza: il Solo paga **molto meno**, per ora circa un settimo di una vittoria 1v1 **[P]**.
- **[R]** Chi perde l'1v1 non riceve monete per la gara. Restano suoi il premio di una zona nuova e quello di un souvenir doppione, che non dipendono dal risultato.
- **[P]** Il pareggio paga a testa il 40% di una vittoria 1v1. Il premio per il nuovo record vale solo in Solo.
- **[R]** Nel Multiplayer si ricevono monete solo da un certo posto in su: in 5 i primi 3, di più verso il primo posto. **[P]** Con meno giocatori paga la prima metà arrotondata per eccesso: 2 su 3, 2 su 4.

Ordine dei premi, dal più basso al più alto [P]:

Sconfitta (niente) → Solo → nuovo record normale in Solo → pareggio → ultimo posto premiato nel Multiplayer → vittoria 1v1 → vittoria Multiplayer

- **Scoperta zona:** premio unico la prima volta che si entra in una zona con una corsa normale. Con un evento raro la zona viene mostrata sulla mappa, ma il premio resta da conquistare. **[P]** Mezza moneta per ogni metro dal via all'inizio della zona; si ricevono anche i premi delle zone attraversate.
- **Eventi rari:** premio speciale secondo la sezione 5.5.
- **Classifiche in lobby:** record normale, vittorie totali e "Fortunati", cioè chi ha raggiunto la fine della mappa.

### 9.1 Souvenir e Album [N]

Nei giochi "Throw a ..." la distanza non dà solo un numero: decide **che cosa si trova**. Qui succede lo stesso.

- A fine corsa si riceve un **souvenir della zona in cui ci si è fermati**: un cactus in miniatura, un pinguino di gomma, un cristallo di lava... Anche una corsa andata male lascia qualcosa.
- Ogni souvenir può uscire in versione **Normale, Oro o Arcobaleno**. Più i click sono precisi, più è facile ottenere le versioni rare: conta la quota di cambi nella zona verde. **[P]** Oro dal 3% al 20%, Arcobaleno dallo 0,3% al 4%. Ogni zona ha 4 souvenir.
- Un evento raro dà il souvenir della zona raggiunta, anche con la prima auto. L'ultimo tratto della mappa ha souvenir esclusivi.
- L'**Album** mostra tutti i souvenir divisi per zona; quelli mancanti sono sagome scure. **[R]** Il nome di una zona mai vista non si scrive da nessuna parte: nell'Album è "ZONA MISTERIOSA".
- Completare la pagina di una zona sblocca una **vernice** a tema, utilizzabile su tutte le auto. Le vernici sono solo estetiche.
- I doppioni (stesso souvenir nella stessa versione) diventano poche monete, in base al livello dell'auto e non alla zona: così un colpo di fortuna non rompe l'economia.
- Come per gli eventi, serve almeno un click. Chi si disconnette non riceve souvenir.

### 9.2 Il Box: monete anche da offline [N]

- Ogni giocatore ha un **Box** in cui sono esposte le sue auto. I tifosi lo visitano e lasciano monete, **anche quando il giocatore è offline**.
- Il guadagno dipende dalle auto possedute, non dai souvenir.
- Le monete si accumulano fino a un limite, poi si fermano. Al rientro: "I tifosi ti hanno lasciato X monete!" e pulsante RITIRA.
- Deve restare un aiuto: **correre rende sempre molto di più che aspettare**.

### 9.3 Obiettivi sempre visibili [N]

- **Breve:** a fine corsa si mostra solo il traguardo più vicino, per esempio "Ti mancano 40 metri alla prossima zona" (con il nome solo se è già stata vista) oppure "Ancora 2 corse come questa per Zigzag". **[P]** Si sceglie tra zona, auto, record e pagina dell'Album quello che richiede meno corse, secondo una stima.
- **Medio:** poche **missioni giornaliere** semplici ("Fai alcuni cambi precisi", "Corri con un amico"). Mai missioni che richiedono un evento fortunato.
- **Lungo:** Album, tutte le auto, fine della mappa.
- **Regalo giornaliero:** cresce con i giorni di gioco. Saltare un giorno non azzera i progressi.

### 9.4 I container

- **[R]** Un container contiene **un'auto intera**, spesso rara. Si compra con le monete o in Robux. Deve essere difficile da ottenere.
- **[R]** Prima di comprare si vede quali auto può contenere. **[P]** Accanto a ognuna c'è la sua percentuale, che Roblox rende obbligatoria per gli acquisti in Robux.
- **[R]** Un'animazione di apertura svela l'auto.
- **[P]** Il nome "container" è provvisorio; "Box" indica già il posto delle auto esposte (sezione 9.2).
- **[P]** Contiene solo auto che si comprano anche nel garage: così nessuna dipende dal caso o dai Robux. Il container è una scommessa: può dare presto un'auto rara, ma ottenere un'auto precisa costa in media più che comprarla.
- **[R] Doppioni:** un'auto già posseduta diventa **monete**. **[P]** Quante dipende dal prezzo dell'auto trovata, ma sono sempre meno del prezzo del container: aprire container non fa guadagnare.
- Il server estrae e salva il risultato prima dell'animazione: chi esce a metà non perde nulla.
- **Robux:** valgono le [regole di Roblox sugli oggetti casuali a pagamento](https://create.roblox.com/docs/production/monetization/paid-random-items.md). Chi ha `ArePaidRandomItemsRestricted` non può comprarli in Robux. Le monete non si vendono in Robux: altrimenti le stesse regole varrebbero anche per i container a monete.

## 10. Lobby

**[R]** È il punto iniziale, dove si sceglie la modalità e si comprano auto e potenziamenti.

**Aspetto:** raduno notturno di tuner in un piazzale coperto, all'inizio della strada. La Città al Neon si vede davanti a tutti.

| Area | Funzione |
|---|---|
| **3 archi colorati** | SOLO (blu), 1v1 (rosso), MULTIPLAYER (oro): ci si entra per giocare |
| **Garage [R]** | Tutte le auto su pedane: le proprie a colori, da scegliere avvicinandosi e cliccando; quelle da comprare in ombra, con prezzo, statistiche, metri ed eventi. Dall'auto in uso si apre il pannello dei potenziamenti |
| **Podio** | Statue dei giocatori con il record normale migliore |
| **Box [N]** | L'Album e le monete da ritirare |
| **Maxischermo** | Gara in corso vista dall'alto, con i segnalini dei giocatori |
| **Modellino della mappa** | Tutte le zone; quelle non raggiunte sono in ombra con "?", la fine è un punto luminoso misterioso |

Le altre schermate si aprono con pulsanti (ALBUM **[N]**, MAPPA, AMICI, OPZIONI). **[R]** Niente pulsante GIOCA: per correre si attraversa un arco.

**Primo accesso:** il giocatore va direttamente a una corsa Solo guidata, con "CLICCA ORA!" al momento giusto e contagiri più lento. Dopo la corsa arriva in lobby. La corsa guidata dà un piccolo premio fisso, non ha eventi rari e non vale come record.

**[N] Primi minuti:** sono i più importanti, perché molti abbandonano subito.

- Il primo click arriva entro pochi secondi dall'ingresso: niente menu né testi lunghi prima.
- La corsa guidata termina con un souvenir fisso e il primo spazio dell'Album riempito.
- La seconda auto si compra dopo circa 7–8 vittorie 1v1 **[R]**: un obiettivo vicino, ma da guadagnare.
- Missioni, Box e amici compaiono uno alla volta nelle corse successive, non tutti insieme.

### 10.1 Eventi del server [N]

- **Notte del Raduno:** appuntamento settimanale breve, a orario fisso e uguale in tutti i server, con conto alla rovescia sul maxischermo. Lobby in festa, più monete e una versione speciale dei souvenir.
- **Meteo a sorpresa:** ogni tanto una zona cambia per qualche minuto (tempesta di neve, eruzione, pioggia di meteore) e i suoi souvenir hanno una versione a tema.
- Gli eventi valgono per tutti i presenti e **non cambiano le probabilità della fortuna**: FINE DEL MONDO esce sempre circa 1 volta su 1000 tra le corse con tutti i cambi azzeccati.
- Le versioni speciali possono tornare: niente contenuti persi per sempre.

## 11. Telecamera, animazioni e suono

### 11.1 Telecamera
**[R]** Terza persona, dietro l'auto e leggermente in alto. **[R]** Niente zoom out in corsa e niente volo iniziale sulla mappa: provati al punto 4.4 e tolti dall'autore. La telecamera resta sempre vicino all'auto, anche negli eventi più rari.

| Momento | Inquadratura |
|---|---|
| Presentazione | Giro attorno alle auto |
| Semaforo | Bassa, vicino alla ruota posteriore, leggero tremolio |
| Partenza | L'auto scatta avanti e la telecamera la rincorre |
| Corsa | Terza persona; il campo visivo si allarga con la velocità |
| Momento fortuna | Primo piano sull'auto e rallentatore solo visivo |
| Evento molto raro | **[R]** Sempre dietro l'auto, che si alza, gira e sbanda a velocità folle (sezione 5.4) |
| Stop | Inquadratura laterale con la distanza gigante; se un'auto è accanto, da più in alto |

**Regola:** la telecamera non deve mai disturbare un click: finché si può cambiare marcia resta dietro l'auto. Il contagiri resta fisso sullo schermo.

Il rallentatore non ferma il cronometro: dopo il primo piano l'auto recupera in modo fluido la posizione calcolata.

### 11.2 Animazioni [R: moltissime]

| Evento | Animazione |
|---|---|
| Attesa | L'auto vibra e saltella, gli scarichi sbuffano, i tifosi saltano |
| Semaforo | Luci che si gonfiano, giri motore in salita |
| Partenza molto precisa | Impennata, fiammate, fumo colorato, onda d'urto |
| Motore bruciato | Colpo di tosse del motore, fumo nero, auto ferma |
| Cambio esatto | Fiammata blu, auto che si allunga, lampo, numero della rarità che sale e rimbalza |
| Cambio vicino | Fiammata media o piccola, numero che cambia colore |
| Cambio sbagliato | Scintille, sobbalzo, ingranaggi che volano, numero che scende |
| Rarità che sale | La scia cresce: linea → doppia → fiamma → arcobaleno |
| Alta velocità | Linee di velocità, ruote sfocate, oggetti a bordo strada che si piegano |
| Cambio zona | Attraversamento del portale, nome della zona a tutto schermo per un attimo |
| Fortuna, eventi comuni | Numero che gira, raffica di vento o fiammata, scia più grande |
| Mega Nitro | Bombole che spuntano dal cofano, fiamme blu, asfalto che si illumina |
| Eventi propri delle Leggendarie **[P]** | Onda Abissale: un'onda gigante porta avanti Deep Drift. Errore di Sistema: Glitch si scompone in pixel e si ricompone più avanti. Supernova: il motore a stella di Nova Prime esplode |
| Razzo Impazzito | Un razzo si aggancia al tetto e trascina l'auto, che rimbalza tra le zone con un'acrobazia a ogni salto |
| Portale Cosmico | Un portale inghiotte l'auto, che corre sulle pareti di un tunnel di luce tra i pianeti e viene risputata molto più avanti |
| **FINE DEL MONDO** | Scena unica descritta nella sezione 5.4 |
| Sorpasso | Lampo tra le corsie, nome dell'avversario che scivola indietro |
| Record superato | Cartello che esplode in coriandoli |
| Fine tempo | L'auto si ferma con il suo oggetto (sezione 8.2; paracadute finché non ce l'ha), sgommata, contatore che scatta |
| Vittoria | L'auto fa un giro su sé stessa, fuochi d'artificio, pioggia di monete |
| Acquisto auto | Telo che vola via, riflettori, coriandoli |
| Apertura di un container **[P]** | Il container trema, luce dalle fessure del colore della fascia, porte che si spalancano, fumo, l'auto che appare |

**Scie [R]:** sempre visibili, due per auto, più lunghe con la velocità, con colore diverso per ogni auto.

### 11.3 Suono
- **[R]** Motore protagonista alla partenza, dove sale mentre si carica; in corsa si sente sopra la musica, un po' più basso degli altri effetti, e ogni marcia si distingue: il tono scende di colpo al cambio e risale piano, dalla prima all'ultima. Suoni morbidi, mai acuti: si riascoltano decine di volte.
- **[R]** Tre suoni di click: sbagliato, buono, perfetto. Alla partenza si sente solo quando l'auto parte davvero.
- Un suono riconoscibile per ogni livello di fortuna; per FINE DEL MONDO, silenzio e poi musica esclusiva.
- **[P]** Il suono del click sale appena di tono con la rarità.
- Musica per lobby e per ogni zona, con dissolvenza sui portali.
- Usare solo audio originale o con licenza valida su Roblox. Stanno tutti in `SoundConfig`, con titolo e licenza.

## 12. Interfaccia

**Stile [R]:** cartoni animati al neon, semplice e leggibile. Fondo sempre scuro e uguale per tutti, forme tonde, bordi spessi; ogni elemento ha un colore proprio: monete e record giallo, Album viola, mappa turchese, amici rosa, coda blu, RIGIOCA e zona da cliccare verde, garage e tempo arancione, uscire rosso. Colori e misure stanno solo in `UIElements`.

**Lobby [R]:** sempre visibili solo le monete e i pulsanti a sinistra. Ogni pulsante apre un pannello a scomparsa, uno alla volta; niente riquadri fissi in mezzo allo schermo. Coda e gara tra amici sono strisce in alto a destra, solo quando servono; i messaggi brevi stanno in basso.

**Durante la corsa:**
- in basso al centro: contagiri con zona verde sfumata e numero della marcia. **[R]** Il momento esatto, del cambio e della carica alla partenza, è sempre al centro della barra: cambia il disegno, non i tempi. Cambio e partenza hanno animazioni proprie;
- in alto al centro: distanza, enorme;
- in alto a destra: tempo rimasto;
- sul lato sinistro: **[R]** tre barre verticali, un terzo della zona ciascuna, che si riempiono in ordine dal basso con il colore della zona; al portale si svuotano e ripartono con il colore nuovo. Ci stanno sopra il giocatore, gli avversari (in cima o in fondo se sono in un'altra zona) e il record, se è in quella zona;
- **[R]** il nome della zona compare solo per un momento, al portale;
- al centro: la nuova rarità dopo ogni click, per un istante; poi resta in alto a destra, sotto il tempo.

**Fine corsa:** **[R]** riquadri piccoli lungo i bordi, così al centro si vede l'auto. Ci sono distanza, posizione, rarità finale, evento ottenuto, dettaglio delle monete, souvenir e traguardo più vicino **[N]**, pulsanti **RIGIOCA** (il più grande), **VAI ALLA LOBBY** e, contro altri, **RIVINCITA [N]**. RIGIOCA è premibile subito, senza aspettare le animazioni. In PvP, RIGIOCA rimette in coda.

**Mobile:** niente pulsanti piccoli in gara; elementi dentro l'area sicura dello schermo.

**Accessibilità:** opzioni per ridurre tremolio, lampi e zoom. La rarità si riconosce dal numero, non solo dal colore.

**Lingua [P]:** testi in un unico modulo, italiano di base, inglese pronto per la pubblicazione.

## 13. Architettura tecnica

### 13.1 Principi
1. **Le auto non usano la fisica di Roblox.** Sono modelli ancorati, senza collisioni, spostati via CFrame a ogni frame secondo `RaceMath`. Alle velocità previste la fisica reale non è affidabile.
2. **Il server decide il risultato:** estrae la fortuna, valida i click, calcola la rarità, calcola distanza e monete.
3. **Il client anima:** calcola la propria auto subito, senza aspettare il server, e quelle avversarie dai click ricevuti.
4. **Più gare insieme sulla stessa strada:** ogni client mostra solo le auto della propria gara. Non servono copie della mappa né altri place.
5. **Stesso calcolo ovunque:** `RaceMath` è condiviso tra server e client e usa un passo di tempo fisso, così la distanza mostrata coincide con quella ufficiale.
6. **Eventi rari:** il server decide il punto di arrivo e lo comunica; il client costruisce un'accelerazione fluida che finisce esattamente lì.
7. **Durante la corsa** il personaggio vero resta fermo in un'area nascosta (`Lobby/HiddenArea`) e a fine corsa, con VAI ALLA LOBBY, torna nel piazzale; nell'auto c'è una sua copia visiva.

### 13.2 Mappa e prestazioni
- La strada è molto lunga: centrarla sull'origine del mondo per limitare gli errori di precisione. La lunghezza massima va scelta con una prova tecnica.
- Moduli di strada in `ReplicatedStorage`, montati **dal client** con un insieme di modelli riutilizzati, davanti e poco dietro l'auto. Non affidarsi allo streaming automatico, troppo lento per queste velocità.
- Precaricare la zona successiva prima del portale.
- Per gli eventi molto rari usare una **versione semplificata** dell'intera strada: una striscia colorata per zona con il suo elemento gigante. Il dettaglio completo si carica nel punto di arrivo.
- Obiettivo: 60 FPS su PC e almeno 30 su telefoni di fascia media. Prevedere una qualità "Bassa" con meno particelle e sfondi.

### 13.3 Struttura del progetto

```text
ReplicatedStorage
├── Shared
│   ├── RaceMath          (formule, sezione 5.1)
│   ├── RaceRules         (controllo di partenza e click, sezione 13.6)
│   ├── RacePrediction    (la propria corsa sul client in attesa del server)
│   ├── GhostRun          (ombre: controllo, forza e scelta, sezione 3)
│   ├── GhostConfig       (numeri delle ombre)
│   ├── RaceConfig        (durata, semaforo, click e rarità, sezione 4)
│   ├── CarConfig         (auto, sezione 8)
│   ├── CarMotion         (come si muove ogni auto: ruote, saltelli, impennata)
│   ├── LandscapeMath     (quanto scorre piano il paesaggio ad alta velocità, sezione 6.3)
│   ├── HorizonMath       (sfondo lontano e traguardo di una zona)
│   ├── AttractionMath    (l'attrazione di una zona: quando parte, dove sta, come si muove)
│   ├── UpgradeConfig     (potenziamenti, sezione 8)
│   ├── ZoneConfig        (zone, sezione 6.2)
│   ├── ZoneTransition    (passaggio da una zona all'altra: quando, luce, lampo e nome)
│   ├── ZoneProgress      (le tre barre della zona: quanto sono piene e dove stanno i segni)
│   ├── PortalShape       (i pezzi dei portali, da ZoneConfig)
│   ├── SceneryMotion     (come si muovono gli elementi ai lati della strada)
│   ├── SpectacleMotion   (linee di velocità, cartello in pezzi, monete e vento sui pali)
│   ├── CameraConfig      (numeri delle inquadrature, sezione 11.1)
│   ├── CameraMotion      (dove sta la telecamera in ogni momento della corsa)
│   ├── LuckMotion        (momento fortuna: rallentatore, numero che gira e pezzi delle scene; i suoi numeri sono in LuckSceneConfig)
│   ├── TravelMotion      (Razzo Impazzito e Portale Cosmico: metri da disegnare, pose dell'auto e tunnel)
│   ├── LuckConfig        (soglie degli eventi, sezione 5.2)
│   ├── FeedbackConfig    (rimbalzi, scossoni, volume e tono del motore)
│   ├── SoundConfig       (tutti gli audio con licenza e volume, sezione 11.3)
│   ├── MusicFade         (passaggio da una musica all'altra)
│   ├── FeedbackMath      (formule di rimbalzi, scossoni e toni)
│   ├── GaugeMotion       (contagiri e carica: dove sta la lancetta, colori e animazioni)
│   ├── RewardConfig      (monete, sezione 9)
│   ├── PlayerData        (forma e valori iniziali dei dati salvati, sezione 13.7)
│   ├── NextGoal          (il traguardo più vicino, sezione 9.3) [N]
│   ├── SouvenirConfig    (souvenir e vernici, sezione 9.1) [N]
│   ├── EventConfig       (eventi del server, sezione 10.1) [N]
│   ├── MissionConfig     (missioni e regalo, sezione 9.3) [N]
│   ├── ContainerConfig   (container: prezzi, auto e probabilità, sezione 9.4)
│   ├── Types             (tipi condivisi)
│   └── Texts             (testi tradotti)
├── Assets
│   ├── Cars
│   ├── Brakes            (i modi di fermarsi, sezione 8.2)
│   ├── ZoneModules
│   ├── ZoneHorizons
│   ├── ZoneAttractions   (l'attrazione di ogni zona, sezione 6.3)
│   ├── MapLOD
│   ├── Souvenirs
│   └── VFX
└── Remotes
ServerScriptService
├── Main                  (avvio)
├── Vendor
│   └── ProfileStore      (salvataggi; MadStudioRoblox, commit 45c9847, licenza Apache 2.0)
└── Services
    ├── DataService       (salvataggi)
    ├── QueueService      (code e abbinamenti)
    ├── GhostService      (registra le corse e le dà come ombre)
    ├── RaceService       (stato gara, validazione, risultato)
    ├── ShopService       (acquisti e selezione auto)
    ├── ContainerService  (acquisto ed estrazione dei container, sezione 9.4)
    ├── LeaderboardService
    ├── AlbumService      (souvenir, Album, vernici) [N]
    ├── BoxService        (monete offline, sezione 9.2) [N]
    ├── MissionService    (missioni e regalo giornaliero) [N]
    ├── ServerEventService (eventi del server) [N]
    └── MetricsService    (statistiche, sezione 13.8) [N]
StarterPlayer/StarterPlayerScripts
├── ClientMain
└── Controllers
    ├── InputController
    ├── RaceController
    ├── LobbyController   (passaggio lobby-gara)
    ├── GarageController  (auto sulle pedane)
    ├── UpgradeController (pannello dei potenziamenti)
    ├── ContainerController (container in lobby: contenuto, acquisto e apertura)
    ├── AlbumController   (l'Album, una pagina per zona)
    ├── MapController     (la mappa delle zone)
    ├── FriendsController (inviti e gara tra amici in lobby)
    ├── PromptView        (il tasto vicino alle auto del garage)
    ├── SouvenirTile      (la casella di un souvenir, nell'Album e a fine corsa)
    ├── CarRenderer
    ├── CarEffects        (fiamme, fumo, scintille, ingranaggi, scie e sgommate di ogni auto)
    ├── CarParachute      (il paracadute di fine corsa)
    ├── OpponentCar       (l'auto di un avversario, rifatta dai suoi click)
    ├── LuckShow          (numero gigante e scena fortunata sopra ogni auto)
    ├── CosmicPortal      (il portale di luce del Portale Cosmico)
    ├── CosmicTunnel      (il tunnel di luce dietro il Portale Cosmico)
    ├── DriverModel       (la copia dell'avatar seduta al volante)
    ├── MapStreamer
    ├── ZoneScenery       (i modelli ai lati della strada e i loro movimenti)
    ├── ModelMover        (sposta i modelli con centinaia di pezzi senza rallentare il gioco)
    ├── ZoneHorizon       (lo sfondo lontano e il traguardo delle zone che li hanno)
    ├── ZoneAttraction    (l'attrazione della zona, che parte quando arriva l'auto)
    ├── RoadLandmarks     (portali tra le zone e archi nei punti importanti)
    ├── ArrivalBoards     (nomi di chi è arrivato in fondo, dove la strada si dissolve)
    ├── ZoneAtmosphere    (cielo, luce, lucine e musica della zona)
    ├── CameraController
    ├── VFXController
    ├── SoundController
    ├── TestDriveController (solo in Studio: T porta l'auto in fondo alla strada, 0-9 forzano un evento)
    ├── RaceGauges        (barra della carica e contagiri)
    ├── ZoneBars          (le tre barre della zona)
    ├── UIElements        (lo stile: colori, riquadri, scritte e pulsanti)
    └── UIController
Workspace
└── Lobby
```

### 13.4 Stati della gara

`InCoda → Preparazione → Presentazione → Semaforo → Corsa → Momento fortuna → Frenata → Risultati`

Nella Preparazione si attende che tutti i client abbiano caricato, entro un limite massimo.

### 13.5 Remote

| Nome | Direzione | Contenuto |
|---|---|---|
| `JoinQueue` / `LeaveQueue` | Client → Server | modalità |
| `QueueUpdate` | Server → Client in coda per il Multiplayer | quanti aspettano, istante della partenza (vuoto se non si è ancora al minimo) |
| `RaceSetup` | Server → Client | id gara, giocatori con nome, auto con potenziamenti e vernice, corsie, record; modalità |
| `RaceReady` | Client → Server | id gara |
| `RaceStart` | Server → Client | istante del verde |
| `Click` | Client → Server | id gara, numero del click, istante; per la partenza, istanti di pressione e rilascio |
| `ClickResult` | Server → Client della gara | id gara, giocatore, numero, istante, nuova rarità (vuota se il click è rifiutato o l'auto non parte); per la partenza, se il motore si è bruciato. Un rifiuto arriva solo a chi ha cliccato |
| `LuckReveal` | Server → Client della gara | id gara, giocatore, evento, rarità definitiva, punto di arrivo |
| `RaceResult` | Server → Client | classifica, distanze, rarità, eventi, monete, record, souvenir e traguardo più vicino **[N]** |
| `BuyCar` / `SelectCar` | Client → Server (RemoteFunction) | id auto → esito |
| `BuyUpgrade` | Client → Server (RemoteFunction) | id auto, id statistica → esito |
| `SelectPaint` **[N]** | Client → Server (RemoteFunction) | id vernice, vuoto per il colore originale → esito |
| `ClaimReward` **[N]** | Client → Server (RemoteFunction) | Box, missione o regalo → esito |
| `CreatePrivateRace` **[N]** | Client → Server (RemoteFunction) | id di chi invitare → id della gara, oppure nil |
| `JoinPrivateRace` **[N]** | Client → Server (RemoteFunction) | id della gara (0: qualunque invito ricevuto) → esito |
| `StartPrivateRace` **[N]** | Client → Server (RemoteFunction) | id della gara → esito; solo chi l'ha creata, con almeno due giocatori |
| `PrivateRaceUpdate` **[N]** | Server → Client | id della gara (nil se chiusa), nomi dei partecipanti, se si è dentro, se si è chi l'ha creata |
| `Rematch` **[N]** | Client → Server | id gara |
| `ServerEvent` **[N]** | Server → Client | evento, inizio, fine |
| `ForceEvent` | Client → Server | id evento da forzare; ascoltato solo in Studio, per le prove |
| `DataUpdate` | Server → Client | monete, auto, record, Album, missioni **[N]** |

Il numero del click è 0 per la partenza, poi la marcia che si sta lasciando. RIGIOCA in Solo manda `JoinQueue` con modalità `"Solo"`. Il cambio automatico non viene comunicato: ogni client lo calcola da sé.

Gli istanti usano `workspace:GetServerTimeNow()`. `RaceStart` va inviato con anticipo sul verde, così tutti vedono lo stesso semaforo.

`LuckReveal` viene inviato solo al momento fortuna, mai prima (scintilla compresa): altrimenti un client modificato potrebbe conoscere il risultato in anticipo. Il numero che gira copre il ritardo di rete.

### 13.6 Sicurezza
- Il client invia solo **quando** ha premuto, lasciato o cliccato, mai distanza, monete, fortuna o rarità.
- Il server controlla: gara esistente, giocatore iscritto, click in ordine e non troppo ravvicinati, istante non nel futuro e arrivato con un ritardo accettabile.
- Se un click non è valido o non arriva, il server applica il cambio automatico.
- Prezzi e possesso di auto e potenziamenti si verificano solo sul server.
- **[N]** Anche souvenir, missioni, regali e monete del Box sono calcolati solo dal server, con l'orario del server.
- Un programma che clicca da solo non si può escludere del tutto: segnalare chi clicca al momento esatto con errori quasi identici per molte corse di fila.

### 13.7 Dati salvati

```lua
{
	version = 1,
	coins = 0,
	ownedCars = { "Rusty" },
	selectedCar = "Rusty",
	upgrades = {},           -- id auto -> livelli di BaseSpeed, StartSpeed, ShiftSpeed
	bestDistance = 0,        -- record normale
	bestLuckyDistance = 0,   -- record con eventi rari
	worldEndCount = 0,       -- volte in cui è uscito FINE DEL MONDO
	wins = 0,
	races = 0,
	rankedRaces = 0,         -- gare contro altri
	rankedStreak = 0,        -- di fila: positivo se vinte, negativo se perse
	averageShare = 0,        -- quanto va lontano di solito, in potenziali dell'auto
	zonesDiscovered = { 1 },
	tutorialDone = false,
	souvenirs = {},          -- [N] id souvenir -> versioni trovate (Normal, Gold, Rainbow)
	paints = {},             -- [N] id delle vernici sbloccate
	selectedPaint = "",      -- [N] vuoto = colore originale
	boxLastClaim = 0,        -- [N] ultimo ritiro dal Box
	missions = {},           -- [N] missioni del giorno e progressi
	dailyGift = { lastDay = 0, count = 0 }, -- [N]
	settings = { music = 1, sfx = 1, reducedMotion = false, quality = "Auto" },
}
```

Salvare all'uscita, periodicamente e alla chiusura del server, con protezione dalle sessioni doppie (per esempio con ProfileStore).

Le ombre stanno in un DataStore a parte (`GhostRuns1`): fino a 40 corse per auto in ognuno dei 5 gruppi, una per giocatore, con id, nome, auto e click. Oltre 30 giorni non si usano più. In Studio non si leggono né si scrivono: ci sono ombre inventate, con nome "Prova".

### 13.8 Statistiche da misurare [N]

Con `AnalyticsService`, dalla prima versione pubblica:

- percorso iniziale: ingresso → primo click → fine prima corsa → seconda corsa → prima auto comprata;
- chi esce entro il primo minuto ed entro i primi tre;
- quanti tornano il giorno dopo, nella prima settimana e nel primo mese;
- corse e minuti per sessione, quota di chi gioca con amici;
- monete guadagnate e spese per fascia di auto.

Si corregge prima il punto in cui escono più giocatori, poi si aggiungono contenuti.

## 14. Piano di sviluppo

| Fase | Contenuto | Si passa oltre quando |
|---|---|---|
| **1. Prototipo** | Una strada grigia, un'auto, semaforo, contagiri, distanza, eventi fortunati senza grafica | Cliccare è già divertente senza grafica |
| **2. Ciclo base** | Monete, salvataggi, poche auto e zone, lobby semplice, record, souvenir e traguardo più vicino **[N]** | Si può giocare in Solo e progredire |
| **3. PvP** | Code, 1v1, Multiplayer, sincronizzazione, gare tra amici e rivincita **[N]** | Tutti i giocatori vedono la stessa classifica |
| **4. Spettacolo** | Animazioni, scie, scene degli eventi rari, suoni | Ogni evento della sezione 11.2 ha la sua animazione |
| **5. Contenuti** | Tutte le auto e le zone scelte, classifiche, tutorial, Box, missioni, eventi del server **[N]** | Il gioco è completo su PC e mobile |
| **6. Container** | Container a monete e in Robux, apertura, doppioni (sezione 9.4) | Un container dà sempre qualcosa di utile e le percentuali mostrate sono vere |
| **7. Pubblicazione** | Nomi definitivi, prestazioni, bilanciamento, icona, copertina, traduzione, statistiche e primi aggiornamenti già pronti **[N]** | Test con giocatori veri superato |

**Dopo la pubblicazione, da decidere:** fantasmi del proprio record, avversari bot, livree oltre alle vernici, altri acquisti in Robux.

**[N] Aggiornamenti regolari:** piccoli e frequenti, meglio se in un giorno fisso vicino al fine settimana. Ognuno aggiunge una cosa visibile: un'auto, una zona, una pagina dell'Album o un meteo. Per questo la regola "si aggiunge solo dalla configurazione" è essenziale.

**[N] Pagina del gioco:** copertina con una sola idea chiara (l'auto minuscola, la strada infinita, la fine luminosa). Nome e immagini devono mostrare ciò che si gioca davvero, senza puntare sulle ricompense.

**[R]** L'unico acquisto in Robux previsto è il container (sezione 9.4). Per altri, preferire l'estetica ed evitare di vendere fortuna in gara: qui pesa molto e toglierebbe equità al PvP.

## 15. Controlli finali

- [ ] Si gioca dall'inizio alla fine con un solo tasto, su PC, mobile e controller.
- [ ] Le auto non si toccano mai.
- [ ] Vince sempre chi ha la distanza maggiore.
- [ ] Server e client mostrano la stessa distanza finale.
- [ ] Senza click la corsa finisce comunque, con un risultato basso.
- [ ] FINE DEL MONDO esce davvero circa 1 volta su 1000 in una simulazione di moltissime corse con tutti i cambi azzeccati, mai se ne manca uno, e mostra 1 su 1.000.000.000.000.
- [ ] FINE DEL MONDO porta in fondo alla mappa anche con la prima auto.
- [ ] Gli altri eventi rari portano più lontano con auto migliori.
- [ ] Dopo un evento raro il record normale e la progressione restano sensati.
- [ ] Si può aggiungere un'auto, una zona o un evento cambiando solo la configurazione.
- [ ] Vincere in PvP paga più di qualsiasi corsa Solo di pari distanza.
- [ ] Nessuno zoom copre o confonde un cambio marcia.
- [ ] Disconnettersi non blocca la gara degli altri.
- [ ] Il client non può assegnarsi monete, distanza o auto.
- [ ] Due gare contemporanee non si vedono e non si disturbano.
- [ ] **[N]** Ogni corsa valida lascia un souvenir della zona di arrivo.
- [ ] **[N]** Correre rende molto più del Box, a parità di tempo.
- [ ] **[N]** Nessuna novità cambia distanza, rarità o probabilità degli eventi.
- [ ] **[N]** Un nuovo giocatore clicca entro pochi secondi e compra la seconda auto dopo circa 7–8 vittorie 1v1.

## 16. Decisioni aperte per l'autore

| Domanda | Scelta attuale |
|---|---|
| Nome del gioco | Drag a Car! (provvisorio) |
| Durata della corsa | 15 secondi, più l'eventuale scena di un evento fortunato; da confermare con i test |
| Numero di auto e zone | Aperto |
| Velocità, prezzi e lunghezze | Da bilanciare con i test |
| Frequenza degli eventi intermedi | Da bilanciare; il più raro esce 1 volta su 1000 tra le corse con tutti i cambi azzeccati e mostra 1 su 1.000.000.000.000 |
| Record normale e fortunato separati? | Sì |
| Numero massimo di giocatori | Piccolo gruppo, da definire |
| Si può potenziare un'auto? | No, si comprano solo auto nuove |
| Lingua | Italiano, poi inglese |
| Acquisti in Robux | Solo i container (sezione 9.4) |
| Doppioni dei container | Monete, sempre meno del prezzo del container |
| Auto esclusive dei container | Nessuna; da confermare |
| Nomi definitivi | Da scegliere tutti insieme nel punto 8.5 della ROADMAP |
| Souvenir, Box, missioni, eventi del server **[N]** | Inclusi, da confermare |
| Rinascita (ripartire da capo in cambio di un bonus) **[N]** | Esclusa; da rivalutare se i giocatori finiscono le auto |

## 17. Analisi dei giochi popolari [N]

Ricerca di dicembre 2026. I dati di gioco vengono in gran parte da guide non ufficiali. Il legame tra una caratteristica e il successo è un'interpretazione, non un fatto dimostrato.

### 17.1 Giochi osservati

| Gioco | Che cosa insegna |
|---|---|
| **Kick a Lucky Block** | Barra a tempo con colpo Perfect, distanza che decide la zona e la rarità, guadagno offline con limite |
| **Throw Food For Animals** | Lancio a tempo, animali migliori più lontano, guadagno offline, bonus amici, evento settimanale |
| **Throw a Seed** | Molte zone in fila, grande collezione, il lancio perfetto aumenta le versioni rare |
| **Throw a Coin** | Ciclo brevissimo, indice da completare, premi con probabilità minuscole |
| **Steal An Egg / Steal a Brainrot** | Idea chiara già dal nome, oggetti rari mostrati a tutti, eventi a orario |
| **Grow a Garden** | Progresso offline, inizio senza spiegazioni, aggiornamento settimanale, regali tra giocatori |
| **Brookhaven / Adopt Me!** | Stare con gli amici, esprimersi con l'avatar, collezionare |
| **Blox Fruits** | Progressione lunga e grandi aggiornamenti che riportano i giocatori |

### 17.2 Fattori comuni e adattamento

| Fattore | Nel nostro gioco | Stato |
|---|---|---|
| Si capisce subito, un solo gesto | Un tasto per tutto | Già presente |
| Tempismo con premio Perfect | Rarità che sale con la precisione | Già presente |
| Più lontano = cose migliori | Souvenir della zona di arrivo | **Nuovo**, 9.1 |
| Collezione con versioni rare | Album, Oro e Arcobaleno, vernici | **Nuovo**, 9.1 |
| Colpo di fortuna da raccontare | FINE DEL MONDO, ora con regalo al server | Rafforzato, 5.4 |
| Un motivo per tornare | Box offline, regalo, missioni | **Nuovo**, 9.2 e 9.3 |
| Prossimo obiettivo vicino | Traguardo a fine corsa | **Nuovo**, 9.3 |
| Giocare con gli amici | Gare private, bonus, rivincita | **Nuovo**, 3 |
| Appuntamenti collettivi | Notte del Raduno, meteo | **Nuovo**, 10.1 |
| Divertimento immediato | Primi minuti più rapidi | Rafforzato, 10 |
| Novità continue | Aggiornamenti piccoli e regolari | **Nuovo**, 14 |

Roblox indica tra i segnali usati per consigliare un gioco: quanti lo provano quando lo vedono, quanti escono subito, i giorni in cui si torna, il tempo giocato e i giorni giocati con amici. Le novità puntano a questi, senza garanzie di risultato.

### 17.3 Meccaniche popolari scartate

| Meccanica | Perché no |
|---|---|
| Rubare agli altri giocatori | Crea frustrazione ed è estranea a una gara di distanza |
| Allenare la forza con click ripetuti | Toglie valore al tempismo, che è il cuore del gioco |
| Gioco automatico | Contraddice la regola di cliccare per ricevere eventi |
| Fortuna a pagamento | Rovina il PvP; inoltre Roblox impone di mostrare le probabilità |
| Scambi tra giocatori | Rischio di truffe e molto lavoro; non serve al lancio |
| Rinascita | Allunga il gioco, ma cambia la progressione: decide l'autore |

### 17.4 Fonti principali

- Roblox, [come funzionano i consigli](https://create.roblox.com/docs/discovery.md), [primi minuti di gioco](https://create.roblox.com/docs/production/game-design/onboarding.md), [oggetti casuali a pagamento](https://create.roblox.com/docs/production/monetization/paid-random-items.md)
- Beebom, [dati Roblox Replay 2026](https://beebom.com/roblox-2026-replay-stats-revealed/)
- ROLearn, [rapporto di novembre 2026](https://rolearn.dev/trend-reports/roblox-market-report-2026-11/)
- GameDiscoverCo, [analisi di Grow a Garden](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu)
- Naavik, [lezioni da Blox Fruits](https://naavik.co/digest/blox-fruits-lessons/) e [Blox Fruits, Brookhaven, Adopt Me!](https://naavik.co/deep-dives/roblox-blox-fruits-brookhaven-adopt-me/)
- Guide: [Kick a Lucky Block](https://allthings.how/kick-a-lucky-block-beginner-guide-weights-zones-and-rebirth-path/), [Throw Food For Animals](https://bloxodes.com/articles/throw-food-for-animals-luck-guide), [evento settimanale di Throw Food For Animals](https://www.ofzenandcomputing.com/throw-food-animals-admin-abuse-event-guide-what-to-prepare/), [Throw a Seed](https://throwaseedcodes.com/training), [Throw a Coin](https://throw-a-coin.wiki/)

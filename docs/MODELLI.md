# Creare un modello 3D

Metodo deciso dall'autore **[R]** per ogni modello nuovo o da rifare: auto, zone, oggetti giganti, souvenir, lobby. Nomi, misure e orientamento finali sono in `AGENTS.md`, "Spazio e modelli"; qui c'è il percorso per arrivarci.

Provato su Rusty (2.9) e sulla Città al Neon (2.8): se per altri modelli qualcosa risulta diverso, correggerlo qui.

## Chi fa cosa

| Chi | Compito |
|---|---|
| **Claude Code** | Chiede se usare Vector, scrive insieme tutte le richieste, poi con la skill `vector` usa il computer dell'autore: invia le richieste, controlla ed esporta i modelli, li importa in Studio e li prepara per il gioco |
| **[Vector](https://heyvector.co/integrations/blender)** | Costruisce il modello nel file aperto in Blender. Non risulta un modo per dargli lavori da un altro programma: la richiesta passa dalla sua chat, dove la scrive Claude |
| **Autore** | Dice se usare Vector, approva lo stile e lascia libero lo schermo mentre Claude usa Studio. Accessi, crediti, pagamenti e termini di Vector restano solo suoi |

**[R] Per ogni modello importante Claude chiede prima se farlo con Vector**, con una domanda sola per tutti i modelli del compito. Senza un sì non invia niente e non ne crea una versione sua, nemmeno di prova, salvo che l'autore gliela chieda. Se Vector non basta, Claude lo dice e aspetta.

**[R] Eccezione per le zone:** palazzi e oggetti di sfondo o secondari li costruisce Claude, con blocchi di Roblox o con Blender (`scripts/costruisci-citta.luau` è l'esempio). A Vector vanno solo i modelli grandi, in primo piano o più importanti.

**[R] Attrazione della zona:** ogni zona nuova ha un oggetto enorme che si muove quando arriva l'auto (GDD 6.3). È un modello importante: la richiesta va nello stesso messaggio degli altri modelli grandi della zona, salvo che si possa usare uno già approvato della stessa zona. Si chiede anche un oggetto vuoto nel punto attorno a cui gira.

**[R] Modo di fermarsi:** ogni nuova auto porta anche l'oggetto con cui si ferma a fine corsa (GDD 8.2). Lo costruisce Vector, mai Claude; la richiesta va nello stesso messaggio di quella dell'auto. File: `blender/<Id auto>Brake.blend`.

Claude Code e Vector non modificano mai la scena nello stesso momento: Claude aspetta la risposta finale di Vector. Una sola chat per volta usa Blender: due punti paralleli non creano modelli insieme.

## Prima si riusa, senza che si capisca

**[R] Prima di chiedere un modello nuovo Claude guarda quelli già fatti** (`blender/*.rbxm`) e riusa ciò che si può trasformare. Chi gioca non deve accorgersene: ogni zona deve sembrare fatta apposta. Riusare fa risparmiare lavoro e crediti di Vector, e la stessa forma si carica una volta sola.

- **Si riusano** gli oggetti secondari e di sfondo: piante, folla, lampioni, casse, panchine, chioschi, scogli, case lontane.
- **Non si riusano** in un'altra zona l'elemento gigante, l'attrazione, i modelli che la rendono riconoscibile, le auto, i modi di fermarsi e i souvenir.
- **Si cambiano almeno tre cose:** colori (ogni pezzo ne ha uno solo, quindi basta cambiarlo), materiale (neve, metallo, neon), misura, rotazione, pezzi tolti o aggiunti, insegna, movimento, oggetti accanto. Solo colore o solo misura non bastano.
- **Deve avere senso nel tema:** gli scogli diventano ghiaccio o meteoriti, il chiosco dei gelati una bancarella di cioccolata calda. Se il modello resta riconoscibile o fuori posto, se ne fa uno nuovo.
- **Lontano dall'originale:** mai lo stesso modello trasformato in due zone vicine, se è in primo piano. Dentro una zona le copie uguali non stanno affiancate: si alternano con altri oggetti e cambiano rotazione, misura o colore.
- **Le modifiche si fanno nello script della zona**, su una copia: il `.rbxm` originale non si tocca, perché lo usa un'altra zona. Se cambia la misura, si ricontrolla lo spazio libero sopra e accanto alla strada.

Nel messaggio che chiede di usare Vector, Claude scrive in una riga quali modelli riusa e come li trasforma, e chiede solo quelli che mancano davvero.

## Prima di iniziare

I controlli e l'esportazione usano solo il programma Blender (`scripts/modelli.sh`). Il server MCP `blender` serve solo per guardare o correggere una scena aperta; se manca e serve, Claude dà all'autore questi passi:

1. `winget install --id=astral-sh.uv -e`, poi riaprire il terminale.
2. `uvx mcp-for-blender install-addon`
3. `claude mcp add --scope user blender uvx mcp-for-blender`
4. In Blender attivare "Interface: MCP for Blender" nelle preferenze, premere **Start MCP Server** e aprire una nuova chat.

L'autore deve avere Vector nello stesso account Windows di Claude Code e Blender preso da blender.org, non dal Microsoft Store.

**Sicurezza:** con quel server un'AI può eseguire qualsiasi codice in Blender. L'autore salva prima gli altri lavori e lo accende solo quando serve. Claude lo usa solo sulla scena del modello: niente altri file, rete o componenti da installare.

## I passi

**[R] Si lavora a blocchi, non un modello per volta:** l'autore interviene in due momenti soli, per dire sì a Vector e per approvare lo stile di tutti i modelli. I passi 3 e 5 li fa Claude con la skill `vector` (`.claude/skills/vector/SKILL.md`); se il controllo del computer non è disponibile, o se l'autore preferisce, li fa lui a mano come scritto qui.

1. **Prima tutto il resto.** Claude finisce ciò che non dipende dai modelli: codice, test, sfondi, atmosfera. Lascia liberi gli spazi per i modelli di Vector, con le misure già decise, e lo verifica.
2. **Tutte le richieste insieme**, solo per i modelli che non si possono ricavare da quelli già fatti. Un solo messaggio che chiede se farli con Vector, con una richiesta per modello, ognuna in un blocco da copiare (schema sotto), in ordine di importanza e con il nome del file da salvare. Poi Claude si ferma e aspetta il sì.
3. **Costruzione in Vector.** Claude con la skill. A mano, l'autore per ogni richiesta: file Blender nuovo, richiesta in Vector, stile approvato, file salvato in `blender/<Id>.blend`. Avvisa quando ci sono tutti. Se ne segnala uno prima, Claude lo controlla subito ma non chiede di importarlo.
4. **Controllo di tutti insieme.** `bash scripts/modelli.sh <Id> <Id> ...` stampa misure, triangoli e difetti, pulisce i file, scrive `build/<Id>.glb` e `.json` e una sola immagine, `build/modelli.png`. Claude confronta con le richieste. Se un file ha un altro nome ne fa una copia con quello giusto; gli originali vanno spostati in `build/`, perché contengono il percorso del computer e la repo è pubblica. I difetti piccoli li corregge da sé; per quelli grandi scrive una sola richiesta di correzione.
5. **Importazione di tutti insieme.** Claude con la skill, dopo l'approvazione dello stile. A mano, Claude dà una tabella: `.glb` da importare → nome con cui salvarlo. L'autore apre Studio con l'account o il gruppo che pubblicherà il gioco, importa ogni `.glb` con il 3D Importer senza sistemare niente, poi click destro → *Save / Export* → *Save to File…* → `build/<Id>-studio.rbxm`. Avvisa quando ha finito.
6. **Nel gioco.** Claude prepara i modelli con gli script qui sotto, fa una prova e consegna. L'autore prova il gioco e approva; solo allora il punto è finito.

| Modelli | Script dopo l'importazione | Risultato |
|---|---|---|
| Auto | `lune run scripts/prepara-auto <Id>` | `Assets/Cars/<Id>.rbxm`, controllato da `tests/CarModelTest.luau` |
| Modo di fermarsi | `lune run scripts/prepara-freno <Id auto>`, da `<Id auto>Brake` | `Assets/Brakes/<Id auto>.rbxm`, controllato da `tests/BrakeModelTest.luau` |
| Zona e souvenir | `lune run scripts/prepara-zona <id zona>`, poi `lune run scripts/costruisci-<zona>` | `Assets/ZoneModules`, `ZoneAttractions`, `MapLOD` e `Souvenirs`, controllati da `tests/ZoneModuleTest.luau` e `tests/SouvenirTest.luau` |
| Effetti, come la bombola del nitro | `lune run scripts/prepara-vfx <Id>` | `Assets/VFX/<Id>.rbxm` |

Ogni zona nuova aggiunge i suoi modelli a `prepara-zona` e ha un suo `costruisci-<zona>`, fatto con i pezzi comuni di `blocchi-zona.luau` (l'esempio è `costruisci-spiaggia`). Finché un modello di Vector manca, il suo posto resta vuoto. Tanti oggetti piccoli si chiedono a Vector in un file solo, in fila lungo X a distanza fissa e con i pezzi chiamati `<Oggetto>_<Pezzo>`: `KITS` in `prepara-zona` li divide in un `.rbxm` ciascuno. Scala, posizione e colori li rimette a posto `modello-importato.luau`, uguale per tutti.

**Nel file Blender:** un oggetto vuoto per ogni Attachment delle auto; un oggetto vuoto `<Pezzo>Pivot` dove un pezzo si muove (lo aggiunge `modelli.sh` se il pezzo ha un'origine sua); la proprietà `Neon` sui pezzi luminosi (la mette `modelli.sh` in base al nome) e `Glow` su quelli che illuminano la strada.

**Le facce girate al contrario** `modelli.sh` le segnala soltanto: girarle in automatico ha già rovinato delle facce giuste.

## La richiesta per Vector

In inglese, breve, con questi punti:

- **Che cosa è** e a cosa serve: gioco Roblox, visto da dietro, dall'alto e ad alta velocità. Tema e dettagli presi dal GDD.
- **Stile:** cartoon, forme grandi e semplici, proporzioni esagerate, sagoma riconoscibile. Originale: niente marchi, loghi o personaggi esistenti.
- **Misure:** 1 unità di Blender = 1 stud, con larghezza, altezza e lunghezza in numeri. Per le auto si parte da quelle di `blocks` in `CarConfig`.
- **Posizione:** davanti verso **+Y** di Blender, che esportando diventa -Z in Roblox; base a Z = 0; origine dove `AGENTS.md` vuole il pivot.
- **Spazio da lasciare libero**, per esempio per la strada, sempre in numeri. **Scritte:** non si modellano; si chiede un pannello vuoto `SignPanel`.
- **Pezzi separati**, elencati uno per uno con nome, colore e, se si muovono, origine. Per le auto i nomi di `AGENTS.md`: ogni ruota con l'origine al centro, carrozzeria, secondo colore, ogni livello dei potenziamenti.
- **Per un modo di fermarsi:** descrivere l'auto a cui appartiene (tema, colori, misure da `CarConfig`) e chiedere un oggetto già aperto, visto soprattutto da dietro e dall'alto, con le misure di `AGENTS.md`. In Blender si estende verso **-Y** e l'origine è dove si lega alla coda. Se ne vedono fino a 5 insieme: al massimo 3.000 triangoli.
- **Colori:** un oggetto per ogni colore, materiali semplici, niente texture. Le parti da verniciare si colorano in Roblox: non devono essere unite alle altre.
- **Leggerezza:** un limite di triangoli per il modello, scelto da Claude secondo quante copie si vedono insieme, e mai più di 20.000 per oggetto. Niente facce nascoste, luci, telecamere o pavimento.
- Trasformazioni applicate, modificatori applicati, normali verso l'esterno.

## Diritti e dati

- I [termini di Vector](https://heyvector.co/terms) cedono all'autore i diritti di Vector sui modelli, ma non dicono chiaramente se si possono usare in un gioco che guadagna: **va chiesto a Vector prima di pubblicare** (fase 6).
- Vector può chiedere il permesso di usare e rivendere i contenuti raccolti. Accettare o no lo decide solo l'autore: Claude non preme mai quel pulsante, nemmeno mentre usa la skill `vector`.
- Nelle richieste a Vector non vanno mai dati personali, chiavi o codice del gioco.

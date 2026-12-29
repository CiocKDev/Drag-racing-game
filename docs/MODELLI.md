# Creare un modello 3D

Metodo deciso dall'autore **[R]** per ogni modello nuovo o da rifare: auto, zone, oggetti giganti, souvenir, lobby. Nomi, misure e orientamento finali sono in `AGENTS.md`, "Spazio e modelli"; qui c'è il percorso per arrivarci.

Provato su Rusty (2.9): se per altri modelli qualcosa risulta diverso, correggerlo qui.

## Chi fa cosa

| Chi | Compito |
|---|---|
| **Claude Code** | Scrive la richiesta per Vector, controlla e corregge la scena in Blender, esporta, prepara il modello per il gioco |
| **[Vector](https://heyvector.co/integrations/blender)** | Costruisce il modello nel file aperto in Blender. Non risulta un modo per dargli lavori da un altro programma: la richiesta passa dalla sua chat |
| **Autore** | Incolla la richiesta in Vector, approva lo stile, importa in Studio e salva il `.rbxm` |

**[R] I modelli li costruisce solo Vector.** Claude non ne crea una versione sua, nemmeno di prova o da confrontare: in Vector l'autore può già scegliere tra più modelli di AI. Se Vector non basta, Claude lo dice e aspetta.

**[R] Eccezione per le zone:** palazzi e oggetti di sfondo o secondari li costruisce Claude, con blocchi di Roblox o con Blender (`scripts/costruisci-citta.luau` è l'esempio). A Vector vanno solo i modelli grandi, in primo piano o più importanti.

Claude Code e Vector non modificano mai la scena nello stesso momento: prima di toccarla, Claude chiede all'autore se Vector ha finito. Una sola chat per volta usa Blender: due punti paralleli non creano modelli insieme.

## Prima di iniziare

Claude controlla di avere gli strumenti di Blender (server MCP `blender`). Se mancano, si ferma e dà all'autore questi passi:

1. `winget install --id=astral-sh.uv -e`, poi riaprire il terminale.
2. `uvx mcp-for-blender install-addon`
3. `claude mcp add --scope user blender uvx mcp-for-blender`
4. In Blender attivare "Interface: MCP for Blender" nelle preferenze, premere **Start MCP Server** e aprire una nuova chat.

L'autore deve avere Vector nello stesso account Windows di Claude Code e Blender preso da blender.org, non dal Microsoft Store.

**Sicurezza:** con quel server un'AI può eseguire qualsiasi codice in Blender. L'autore salva prima gli altri lavori e lo accende solo quando serve. Claude lo usa solo sulla scena del modello: niente altri file, rete o componenti da installare.

## I passi

1. **Richiesta.** Claude la scrive in chat, in un solo blocco da copiare (schema sotto), e si ferma. L'autore la incolla in Vector. Solo se l'autore lo chiede, Claude prova a scriverla in Vector con il controllo dello schermo.
2. **Controllo in Blender.** Quando l'autore dice che Vector ha finito, Claude verifica con dei comandi nomi, misure, orientamento, triangoli e pezzi separati, e guarda al massimo 3 immagini piccole. I difetti piccoli li corregge da sé; per quelli grandi scrive una sola richiesta di correzione.
3. **Stile.** L'autore guarda il modello in Blender e lo approva **prima** dell'esportazione.
4. **Esportazione.** Il file Blender finito va in `blender/<Id>.blend`, nella repo, senza percorsi del computer dentro: la repo è pubblica. Per le auto `scripts/esporta-auto.py` scrive `build/<Id>.glb` e `build/<Id>.json`; il file Blender deve avere un oggetto vuoto per ogni Attachment e la proprietà `Neon` (e `Glow`, se illumina la strada) sui pezzi luminosi.
5. **Studio.** L'autore importa il `.glb` con il 3D Importer, con l'account o il gruppo che pubblicherà il gioco, senza sistemare niente. Poi click destro sul modello → *Save to File*: per le auto `build/<Id>-studio.rbxm`, per il resto la cartella giusta di `Assets`.
6. **Preparazione.** Per le auto `lune run scripts/prepara-auto <Id>` rimette scala e posizione, aggiunge `Root`, pivot, Attachment, `PaintSlot` e `Upgrades` e salva il `.rbxm` in `Assets/Cars`; `tests/CarModelTest.luau` lo controlla. Poi una prova nel gioco.

Per le **zone** cambia solo la fine: `esporta-auto.py` va bene anche qui, ogni file importato si salva in `build/<Id>-studio.rbxm`, poi `lune run scripts/prepara-zona` e `lune run scripts/costruisci-citta` (i loro equivalenti per le altre zone). Un oggetto vuoto `<Pezzo>Pivot` segna il punto attorno a cui un pezzo si muove.

Imparato con la Città al Neon: Vector rispetta bene misure, nomi e origini se la richiesta li elenca uno per uno. Lo spazio da lasciare libero per la strada va scritto in numeri. Le scritte non si modellano: si chiede un pannello vuoto `SignPanel`. Le facce viste al contrario si cercano solo da sopra il terreno: le basi sono aperte sotto, e girarle in automatico le rovina.

## La richiesta per Vector

In inglese, breve, con questi punti:

- **Che cosa è** e a cosa serve: gioco Roblox, visto da dietro, dall'alto e ad alta velocità. Tema e dettagli presi dal GDD.
- **Stile:** cartoon, forme grandi e semplici, proporzioni esagerate, sagoma riconoscibile. Originale: niente marchi, loghi o personaggi esistenti.
- **Misure:** 1 unità di Blender = 1 stud, con larghezza, altezza e lunghezza in numeri. Per le auto si parte da quelle di `blocks` in `CarConfig`.
- **Posizione:** davanti verso **+Y** di Blender, che esportando diventa -Z in Roblox; base a Z = 0; origine dove `AGENTS.md` vuole il pivot.
- **Pezzi separati**, con i nomi di `AGENTS.md`: ogni ruota con l'origine al centro, carrozzeria, secondo colore, ogni livello dei potenziamenti.
- **Colori:** un oggetto per ogni colore, materiali semplici, niente texture. Le parti da verniciare si colorano in Roblox: non devono essere unite alle altre.
- **Leggerezza:** un limite di triangoli per il modello, scelto da Claude secondo quante copie si vedono insieme, e mai più di 20.000 per oggetto. Niente facce nascoste, luci, telecamere o pavimento.
- Trasformazioni applicate, modificatori applicati, normali verso l'esterno.

## Diritti e dati

- I [termini di Vector](https://heyvector.co/terms) cedono all'autore i diritti di Vector sui modelli, ma non dicono chiaramente se si possono usare in un gioco che guadagna: **va chiesto a Vector prima di pubblicare** (fase 6).
- Vector può chiedere il permesso di usare e rivendere i contenuti raccolti. Accettare o no lo decide solo l'autore: Claude non preme mai quel pulsante.
- Nelle richieste a Vector non vanno mai dati personali, chiavi o codice del gioco.

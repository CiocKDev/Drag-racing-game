# Drag a Car! (nome provvisorio)

Gioco Roblox di drag racing cartoon con un solo tasto: vince chi arriva più lontano. In sviluppo.

**Sei un'AI? Leggi [AGENTS.md](AGENTS.md) prima di fare qualsiasi cosa.**

| Documento | A cosa serve |
|---|---|
| [docs/ROADMAP.md](docs/ROADMAP.md) | I punti da fare, in ordine |
| [docs/GDD.md](docs/GDD.md) | Design del gioco |
| [AGENTS.md](AGENTS.md) | Regole di lavoro: nomi, cartelle, git, controlli |
| [docs/LEARNINGS.md](docs/LEARNINGS.md) | Ciò che le AI hanno imparato |

## Preparare il PC (una volta sola, Windows)

1. Installa [Roblox Studio](https://create.roblox.com/), [Git](https://git-scm.com/), [Rokit](https://github.com/rojo-rbx/rokit/releases) e [GitHub CLI](https://cli.github.com/).
2. In un terminale nuovo esegui `gh auth login` e accedi con l'account della repo.
3. In Studio: **Assistant → … → Manage MCP Servers → Enable Studio as MCP server**, poi collega Claude Code dal collegamento rapido. Così Claude può avviare il gioco e leggere gli errori.

## Sviluppare con Claude Code

1. Apri una **nuova chat** in questa cartella e scrivi:

   ```text
   /punto 1.1
   ```

2. Rispondi alle eventuali domande. Claude lavora su un ramo e apre una pull request.
3. Apri in Studio il file `build/Prova.rbxl` che ti indica e prova ciò che c'è scritto in "Vedrai".
4. Se ti convince, unisci la pull request **con il pulsante su GitHub**: non costa token. Altrimenti scrivi nella stessa chat tutte le correzioni in un solo messaggio.
5. Per il punto successivo apri un'altra chat, dopo aver unito quella prima. Le copie di gioco più vecchie del punto precedente si eliminano da sole.

**Per consumare meno:** ogni messaggio in una chat lunga la fa rileggere tutta. Un'idea che non riguarda il punto va in una chat nuova.

Per bug e modifiche libere scrivi normalmente che cosa vuoi: le regole vengono lette da sole. Due chat insieme solo sui punti che la ROADMAP segna come paralleli, ognuna nel suo worktree.

## Provare il gioco mentre viene modificato

Per una prova veloce basta `build/Prova.rbxl`. Questi passi servono per vedere le modifiche dal vivo.

1. Doppio click su `dev.cmd` nella cartella del ramo da provare. La prima volta chiede di confermare gli strumenti e crea `DragRacingGame.rbxl`.
2. Apri `DragRacingGame.rbxl` in Studio, poi **Plugins → Rojo → Connect**.
3. Premi Play. Le modifiche ai file arrivano in Studio da sole.

`check.cmd` esegue tutti i controlli. Il codice si modifica solo nei file della repo, mai in Studio. I modelli fatti in Studio si salvano con click destro → *Save to File* (`.rbxm`) nella cartella indicata in AGENTS.md. Per crearne di nuovi con Vector e Blender: `/vector <Id>` in Claude Code; il metodo è in [docs/MODELLI.md](docs/MODELLI.md).

## Usare altre AI

Claude Code su questo PC usa il tuo accesso a GitHub e non richiede token. Un'AI online va collegata **solo a questa repo** con Contents e Pull requests in lettura e scrittura e Actions in lettura; nient'altro. Chiedile: "Leggi AGENTS.md e segui .claude/skills/punto/SKILL.md per il punto 1.1". Un token non va mai scritto in chat, nei file o nei commit.

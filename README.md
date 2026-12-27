# Drag a Car! (nome provvisorio)

Gioco Roblox di drag racing cartoon con un solo tasto: vince chi arriva più lontano. In sviluppo.

**Sei un'AI? Leggi [AGENTS.md](AGENTS.md) prima di fare qualsiasi cosa.**

| Documento | A cosa serve |
|---|---|
| [AGENTS.md](AGENTS.md) | Regole di lavoro: nomi, cartelle, git, controlli |
| [docs/GDD.md](docs/GDD.md) | Design del gioco |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Compiti, ordine e dipendenze |
| [docs/LEARNINGS.md](docs/LEARNINGS.md) | Ciò che le AI hanno imparato |

## Cosa chiedere a un'AI

> Lavora sulla repo CiocKDev/Drag-racing-game. Leggi AGENTS.md e fai il compito 1.1 della ROADMAP.

Oppure descrivi a parole tue la modifica o il bug. Una chat per compito; due AI insieme solo su compiti con file diversi.

## Provare il gioco (Windows)

1. Installa [Roblox Studio](https://create.roblox.com/) e [Rokit](https://github.com/rojo-rbx/rokit/releases).
2. Doppio click su `dev.cmd`. La prima volta chiede di confermare gli strumenti e crea `DragRacingGame.rbxl`.
3. Apri `DragRacingGame.rbxl` in Studio, poi **Plugins → Rojo → Connect**.
4. Premi Play. Le modifiche ai file arrivano in Studio da sole.

`check.cmd` esegue tutti i controlli. Il codice si modifica solo nei file della repo, mai in Studio. I modelli fatti in Studio si salvano con click destro → *Save to File* (`.rbxm`) nella cartella indicata in AGENTS.md.

## Permessi per le AI

Accesso **solo a questa repo**:

| Permesso GitHub | Livello | Serve per |
|---|---|---|
| Contents | Read and write | Leggere, creare rami, inviare codice |
| Pull requests | Read and write | Aprire e aggiornare le pull request |
| Actions | Read | Leggere l'esito dei controlli |
| Workflows | Read and write | Solo per modificare `.github/workflows`; di norma non darlo |

Non servono Administration, Secrets o altro. Un token non va mai scritto in chat, nei file o nei commit.

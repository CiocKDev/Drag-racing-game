---
name: punto
description: Svolge un punto della ROADMAP dall'inizio alla pull request. Uso - /punto 1.1
argument-hint: "[numero del punto, es. 1.1]"
disable-model-invocation: true
---

Svolgi il punto **$ARGUMENTS** di `docs/ROADMAP.md`. Le regole sono in `AGENTS.md`: qui c'è solo l'ordine dei passi.

Se manca il numero, mostra il primo punto non fatto con le dipendenze pronte e chiedi conferma.

1. **Prepara.** `git fetch origin`. Leggi `AGENTS.md`, `docs/LEARNINGS.md`, il punto nella versione di `origin/main` e le sezioni del GDD che cita.
2. **Controlla.** Fermati e avvisa l'autore se il punto è già `[x]`, se un punto sotto "Dopo" non lo è, o se una pull request aperta (`gh pr list`) tocca gli stessi file.
3. **Chiedi.** Se c'è "Serve l'autore" o manca una decisione di design, fai tutte le domande insieme, adesso. Non chiedere ciò che l'autore ha già scritto.
4. **Ramo.** Parti da `origin/main` aggiornato: `feat/<numero>-<nome-breve>`. Se sei in un worktree resta lì. Se ci sono modifiche non salvate che non sono tue, non toccarle e avvisa.
5. **Lavora** solo su questo punto, con commit piccoli. Dopo il primo invio apri la pull request come bozza (`gh pr create --draft`).
6. **Verifica.** Esegui `bash scripts/check.sh`. Poi prova ogni voce di "Finito quando", in Studio se hai il suo server MCP. Annota per ciascuna: provata, e come, oppure non provata.
7. **Chiudi.** Aggiorna LEARNINGS se serve. Metti `[x]` nella ROADMAP solo se ogni voce è verificata o l'autore ha confermato quelle che poteva provare solo lui. Invia, togli la bozza (`gh pr ready`) e controlla l'esito su GitHub (`gh pr checks`).
8. **Racconta** in breve: che cosa si vede di nuovo premendo Play, come provarlo passo per passo, che cosa non è stato provato, link alla pull request. Non unirla: decide l'autore.

Senza `gh`, invia il ramo e dai all'autore il link `https://github.com/CiocKDev/Drag-racing-game/pull/new/<ramo>`.

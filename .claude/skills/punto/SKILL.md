---
name: punto
description: Svolge un punto della ROADMAP dall'inizio alla pull request. Uso - /punto 1.1
argument-hint: "[numero del punto, es. 1.1]"
disable-model-invocation: true
---

Svolgi il punto **$ARGUMENTS** della ROADMAP. Le regole sono in `AGENTS.md`, già caricato: non rileggerlo.

1. **Prepara.** Una sola chiamata: `bash scripts/punto.sh $ARGUMENTS`. Crea ramo e copia, elimina le copie vecchie e mostra tutto ciò che serve leggere. Se risponde `FERMO`, dillo all'autore e fermati. Senza numero mostra il prossimo punto: chiedi conferma. Poi entra nella cartella indicata (`EnterWorktree` con il suo `path`, se c'è) e lavora solo lì.
2. **Chiedi** in un solo messaggio ciò che è sotto "Serve l'autore" e le decisioni di design mancanti; se una pull request aperta tocca gli stessi file, avvisa. Se non c'è niente da chiedere, prosegui.
3. **Costruisci.** Leggi in una chiamata i file che cambierai, poi scrivi codice e test. Qui vanno quasi tutti i token. Se servono modelli 3D segui `docs/MODELLI.md`, che sta già nel compito: prima tutto ciò che non dipende dai modelli, poi un solo messaggio che chiede se fare con Vector i modelli importanti, con le richieste già scritte (gli sfondi delle zone li fai tu, senza chiedere). Al sì dell'autore usa la skill `vector`: costruisce, esporta e importa al posto suo, e si ferma solo per fargli approvare lo stile.
4. **Verifica** le voci di "Finito quando": con i test tutto ciò che è calcolo o regola, in Studio solo ciò che si vede o si sente (una prova, 3 schermate piccole al massimo). Ciò che richiede di giocare lo prova l'autore.
5. **Consegna.** Aggiorna `[x]` e LEARNINGS se serve, fai il commit, poi una sola chiamata:

   ```bash
   bash scripts/consegna.sh "feat: <numero> <titolo>" <<'FINE'
   Che cosa cambia per chi gioca, come provarlo, che cosa non è stato provato.
   FINE
   ```

   Se un controllo fallisce, correggi e ripeti. Per le correzioni successive: commit e `bash scripts/consegna.sh`.
6. **Racconta** in poche righe: che cosa si vede di nuovo, come provarlo (`build/Prova.rbxl` si apre in Studio senza Rojo; dai il percorso completo), che cosa non è stato provato, link alla pull request. Non unirla: decide l'autore.

# Cose imparate

Memoria comune delle AI. **Leggila tutta prima di lavorare; aggiungi prima di finire.**

Scrivi solo ciò che è stato verificato e che non si capisce leggendo il codice: trappole di Roblox, cause di bug difficili, tentativi falliti, misure di prestazioni. Le regole vanno in AGENTS.md, le scelte di design nel GDD, i compiti in ROADMAP.

Formato, una voce per riga nella sezione giusta:

`- (AAAA-MM-GG) **Fatto in breve.** Perché succede e che cosa fare. File: ...`

Se una voce è diventata falsa, correggila o cancellala. Se ce n'è già una simile, completa quella.

## Strumenti e flusso di lavoro

- (2026-12-27) **Sul PC dell'autore `rojo` da terminale può fallire.** Nel PATH c'è prima Aftman, che non conosce questo progetto. Usare `dev.cmd` e `check.cmd`, oppure mettere `%USERPROFILE%\.rokit\bin` all'inizio del PATH.
- (2026-12-27) **Rojo cancella ciò che non conosce nelle cartelle che gestisce.** Le cartelle di `Assets` e `Lobby` sono protette da `init.meta.json` con `ignoreUnknownInstances`; una nuova sottocartella di modelli deve avere lo stesso file.

- (2026-12-27) **Il lint può fallire per colpa della rete.** Se il messaggio è `Could not collect standard library`, selene non è riuscito a scaricare le API di Roblox: il codice non c’entra. `check.sh` riprova tre volte; se fallisce ancora, rilanciare i controlli. File: scripts/check.sh

## Luau e API di Roblox

## Gara e calcoli

## Rete e sicurezza

## Mappa, modelli e prestazioni

## Interfaccia, telecamera e suono

## Salvataggi

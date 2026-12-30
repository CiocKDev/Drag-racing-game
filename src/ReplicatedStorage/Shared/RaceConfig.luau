--!strict
-- Numeri della corsa uguali per tutte le auto. Tempi in secondi, distanze in metri.

local Types = require("./Types")

-- Colore della scritta "1 su N": vale l'ultima riga con minRarity raggiunta.
local RARITY_TIERS: { Types.RarityTier } = {
	{ minRarity = 2, colorHex = "#FFFFFF" }, -- provvisorio
	{ minRarity = 100, colorHex = "#5AC3FF" }, -- provvisorio
	{ minRarity = 10000, colorHex = "#46E15F" }, -- provvisorio
	{ minRarity = 1000000, colorHex = "#FFCD32" }, -- provvisorio
	{ minRarity = 1000000000, colorHex = "#FF6EF5" }, -- provvisorio
}

local RaceConfig = {
	-- Durata della corsa dal verde, uguale per tutti: è l'unico punto in cui è scritta. Solo la scena di
	-- un evento raro può finire più tardi.
	DURATION_SECONDS = 15, -- provvisorio
	-- Attesa prima della prima luce, in cui i click non contano: è la presentazione di mappa e auto.
	READY_SECONDS = 3, -- provvisorio
	YELLOW_LIGHT_COUNT = 3, -- provvisorio
	-- Tempo tra una luce e la successiva, verde compreso.
	LIGHT_INTERVAL_SECONDS = 0.8, -- provvisorio

	-- Partenza: per quanto tempo tenere premuto prima del verde. L'ideale cade a metà tra due luci,
	-- così non basta premere a ritmo col semaforo.
	IDEAL_HOLD_SECONDS = 1.2, -- provvisorio
	-- Oltre questo tempo il motore si brucia e l'auto non parte.
	BURN_HOLD_SECONDS = 1.6, -- provvisorio
	-- Oltre questo errore rispetto all'ideale la precisione non aiuta più: resta solo la fortuna.
	HOLD_RANGE_SECONDS = 0.4, -- provvisorio
	-- Errore massimo di una partenza buona e di una perfetta: cambia solo il suono.
	GOOD_START_SECONDS = 0.12, -- provvisorio
	PERFECT_START_SECONDS = 0.045, -- provvisorio
	-- Attesa tra una partenza mancata e la fine della corsa di quel giocatore.
	FAILED_START_SECONDS = 2, -- provvisorio
	-- Contro altri, secondi dal verde in cui chi non è partito guarda prima di poter scegliere.
	FAILED_START_WATCH_SECONDS = 5, -- provvisorio

	-- La rarità "1 su N" è un numero scenico, non una probabilità vera: serve a stupire.
	-- Nasce da spinta della precisione × fortuna. Una partenza esatta vale questa spinta, una fuori portata 1.
	START_MAX_BOOST = 60, -- provvisorio
	-- Più è alto, più la spinta crolla appena ci si allontana dal momento esatto.
	BOOST_SHARPNESS = 4, -- provvisorio
	-- Più è alto, più i numeri rari diventano enormi; quelli comuni restano piccoli.
	RARITY_GROWTH = 1.7, -- provvisorio
	MIN_RARITY = 2,
	-- Chi ha azzeccato almeno un cambio non scende sotto questa rarità: con le auto forti basta per
	-- uscire dalla prima zona, con le prime sono pochi metri.
	MIN_RARITY_AFTER_HIT = 100, -- provvisorio

	-- Cambio marcia: il momento esatto cade poco prima di fondo scala, uguale per tutte le marce.
	SHIFT_IDEAL_BEFORE_LIMIT_SECONDS = 0.45, -- provvisorio
	-- Oltre questo errore il click è sbagliato del tutto: resta solo la fortuna.
	SHIFT_RANGE_SECONDS = 0.4, -- provvisorio
	-- Più è alto, più la zona verde è stretta.
	SHIFT_SHARPNESS = 2.5, -- provvisorio
	-- Quota centrale della zona verde, in giallo, in cui il click suona perfetto.
	PERFECT_ZONE_SHARE = 0.35, -- provvisorio
	-- Dopo un cambio azzeccato il margine del successivo si stringe, dopo uno sbagliato si allarga un
	-- po'. Gli effetti si sommano: azzeccarli tutti diventa sempre più difficile.
	-- Questo è il margine dell'ultimo cambio per chi ha azzeccato tutti gli altri: così non dipende
	-- dal numero di marce.
	LAST_SHIFT_EASE = 0.32, -- provvisorio
	-- Quanta parte di un cambio azzeccato si recupera con uno sbagliato.
	MISS_EASE_RECOVERY = 0.5, -- provvisorio
	-- Lo stesso per chi non ne ha ancora azzeccato nessuno: le marce si allungano, e con meno la zona
	-- verde sulla barra sembrerebbe restringersi.
	ALL_MISSED_EASE_RECOVERY = 0.75, -- provvisorio
	-- Il margine non diventa mai più largo di così: sbagliare apposta non deve convenire.
	MAX_SHIFT_EASE = 1.9, -- provvisorio
	-- Quanto si moltiplica la rarità con tutti i cambi esatti, e quanto si divide con tutti sbagliati.
	-- È il totale della corsa: ogni cambio ne vale una parte, così più marce non danno di più.
	SHIFTS_MAX_GAIN = 1000, -- provvisorio
	SHIFTS_MAX_LOSS = 100, -- provvisorio
	-- Quanto il motore batte sul limitatore prima di cambiare da solo.
	LIMITER_SECONDS = 0.4, -- provvisorio
	-- L'ultimo cambio non arriva mai più tardi di così: meno tempo farebbe schizzare la velocità.
	LAST_SHIFT_BEFORE_FINISH_SECONDS = 3, -- provvisorio
	-- Dopo l'ultimo cambio i giri ripartono da dov'erano, al massimo da qui.
	MAX_FINAL_START_REVS = 0.9, -- provvisorio
	-- Poi salgono sempre più piano verso questo valore, senza raggiungerlo: il limitatore resta lontano.
	FINAL_REVS = 0.98, -- provvisorio
	-- Più è alto, più salgono lentamente.
	FINAL_REVS_SECONDS = 3, -- provvisorio
	-- Dopo ogni cambio i click non contano per questo tempo: evita i doppi tocchi.
	CLICK_LOCKOUT_SECONDS = 0.2, -- provvisorio

	-- Tetto per i click: da "1 su mille miliardi" in poi è FINE DEL MONDO (punto 1.5).
	MAX_CLICK_RARITY = 999999999999, -- provvisorio
	RARITY_TIERS = RARITY_TIERS,

	-- Con questa rarità si raggiunge il potenziale dell'auto; oltre, lo si supera.
	RARITY_AT_POTENTIAL = 250000, -- provvisorio
	-- Sotto il potenziale: più è alto, prima si ferma chi sbaglia molto.
	BAD_RUN_SHARPNESS = 3, -- provvisorio

	-- Finché restano cambi si punta solo a questa parte dei metri: così chi crolla alla fine non li ha
	-- già percorsi, e dopo l'ultimo cambio c'è lo scatto finale.
	PACE_BEFORE_LAST_SHIFT = 0.7, -- provvisorio

	-- Più è alto, più l'auto impiega a raggiungere la velocità massima.
	ACCELERATION_SECONDS = 2.5, -- provvisorio
	-- Frenata scenica dopo lo scadere: non cambia la distanza valida.
	BRAKE_SECONDS = 2, -- provvisorio
	-- Le auto più veloci frenano in meno tempo: oltre questi metri uscirebbero dalla strada.
	MAX_BRAKE_DISTANCE = 1800, -- provvisorio

	-- Corsie affiancate. Dispari, così in Solo si corre in quella centrale.
	LANE_COUNT = 5, -- provvisorio
	LANE_WIDTH_STUDS = 14, -- provvisorio

	-- Multiplayer: quanti servono per partire e quanti al massimo, uno per corsia.
	MULTIPLAYER_MIN_RACERS = 3, -- provvisorio
	MULTIPLAYER_MAX_RACERS = 5,
	-- Raggiunto il minimo, contando anche le ombre, quanto si aspettano altri giocatori veri.
	MULTIPLAYER_COUNTDOWN_SECONDS = 5, -- provvisorio

	-- Quanto può metterci un click ad arrivare al server: oltre, non vale.
	MAX_CLICK_DELAY_SECONDS = 1, -- provvisorio
	-- Gli orologi di client e server non coincidono alla perfezione.
	CLOCK_TOLERANCE_SECONDS = 0.1, -- provvisorio
	-- Quanto il server aspetta un client che non ha finito di caricare.
	READY_TIMEOUT_SECONDS = 10, -- provvisorio
	-- Messaggi accettati ogni secondo da un giocatore: gli altri si ignorano.
	MAX_MESSAGES_PER_SECOND = 20, -- provvisorio
}

return RaceConfig

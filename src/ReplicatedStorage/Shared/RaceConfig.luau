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
	-- Durata della corsa dal verde, uguale per tutti: è l'unico punto in cui è scritta.
	DURATION_SECONDS = 15, -- provvisorio
	-- Attesa prima della prima luce, in cui i click non contano.
	READY_SECONDS = 2, -- provvisorio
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
	-- Attesa tra una partenza mancata e la fine della corsa in Solo.
	FAILED_START_SECONDS = 2, -- provvisorio

	-- La rarità "1 su N" è un numero scenico, non una probabilità vera: serve a stupire.
	-- Nasce da spinta della precisione × fortuna. Una partenza esatta vale questa spinta, una fuori portata 1.
	START_MAX_BOOST = 500, -- provvisorio
	-- Più è alto, più la spinta crolla appena ci si allontana dal momento esatto.
	BOOST_SHARPNESS = 4, -- provvisorio
	-- Più è alto, più i numeri rari diventano enormi; quelli comuni restano piccoli.
	RARITY_GROWTH = 1.7, -- provvisorio
	MIN_RARITY = 2,
	-- Tetto per i click: da "1 su mille miliardi" in poi è FINE DEL MONDO (punto 1.5).
	MAX_CLICK_RARITY = 999999999999, -- provvisorio
	RARITY_TIERS = RARITY_TIERS,

	-- Con questa rarità si raggiunge il potenziale dell'auto; oltre, lo si supera.
	RARITY_AT_POTENTIAL = 250000, -- provvisorio
	-- Quota della velocità massima con la rarità più bassa, MIN_RARITY.
	MIN_SPEED_FACTOR = 0.55, -- provvisorio

	-- Più è alto, più l'auto impiega a raggiungere la velocità massima.
	ACCELERATION_SECONDS = 2.5, -- provvisorio
	-- Frenata scenica dopo lo scadere: non cambia la distanza valida.
	BRAKE_SECONDS = 2, -- provvisorio
	ROAD_LENGTH = 1200, -- provvisorio, fino a ZoneConfig (punto 1.4)
}

return RaceConfig

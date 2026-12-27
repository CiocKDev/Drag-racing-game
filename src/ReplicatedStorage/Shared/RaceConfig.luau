--!strict
-- Numeri della corsa uguali per tutte le auto. Tempi in secondi, distanze in metri.

local Types = require("./Types")

local START_FACTORS: { [Types.Judgment]: number } = {
	Perfect = 1, -- provvisorio
	Great = 0.95, -- provvisorio
	Good = 0.88, -- provvisorio
	Bad = 0.75, -- provvisorio
}

local RaceConfig = {
	-- Durata della corsa dal verde, uguale per tutti: è l'unico punto in cui è scritta.
	DURATION_SECONDS = 15, -- provvisorio
	-- Attesa prima della prima luce, in cui i click non contano.
	READY_SECONDS = 2, -- provvisorio
	YELLOW_LIGHT_COUNT = 3, -- provvisorio
	-- Tempo tra una luce e la successiva, verde compreso.
	LIGHT_INTERVAL_SECONDS = 0.8, -- provvisorio
	-- Se nessuno preme, l'auto parte da sola dopo questa attesa dal verde.
	AUTO_START_SECONDS = 1.5, -- provvisorio
	-- Partenza: quanto tenere premuto. L'ideale dura due luci: si preme al secondo giallo.
	IDEAL_HOLD_SECONDS = 1.6, -- provvisorio
	-- Oltre questo tempo il motore si brucia e l'auto non parte.
	BURN_HOLD_SECONDS = 2, -- provvisorio
	-- Errore massimo rispetto alla carica ideale per ogni giudizio. Oltre l'ultimo è Bad.
	HOLD_WINDOWS = {
		Perfect = 0.03, -- provvisorio
		Great = 0.2, -- provvisorio
		Good = 0.35, -- provvisorio
	},
	-- Errore massimo del rilascio rispetto al verde, prima o dopo, per ogni giudizio. Oltre l'ultimo è Bad.
	RELEASE_WINDOWS = {
		Perfect = 0.03, -- provvisorio
		Great = 0.22, -- provvisorio
		Good = 0.4, -- provvisorio
	},
	-- Quanto si può anticipare il rilascio senza perdere la carica. L'auto parte comunque al verde.
	EARLY_RELEASE_SECONDS = 0.12, -- provvisorio
	-- Attesa tra il motore bruciato e la fine della corsa.
	BURNED_END_SECONDS = 2, -- provvisorio
	-- Quota della velocità massima ottenuta con ogni giudizio.
	START_FACTORS = START_FACTORS,
	-- Più è alto, più l'auto impiega a raggiungere la velocità massima.
	ACCELERATION_SECONDS = 2.5, -- provvisorio
	-- Frenata scenica dopo lo scadere: non cambia la distanza valida.
	BRAKE_SECONDS = 2, -- provvisorio
	ROAD_LENGTH = 1200, -- provvisorio, fino a ZoneConfig (punto 1.4)
}

return RaceConfig

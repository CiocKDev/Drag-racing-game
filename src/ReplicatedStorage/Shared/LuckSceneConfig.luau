--!strict
-- Numeri di ciò che si vede nel momento fortuna (GDD 5.4 e 11.1). Non cambiano la corsa: metri e tempi
-- ufficiali stanno in LuckConfig. Tempi in secondi, distanze in studs.

local Types = require("./Types")

-- Vale per gli eventi che non hanno una riga in SCENES.
local DEFAULT_SCENE: Types.LuckScene = {
	holdSeconds = 0.15, -- provvisorio
	releaseSeconds = 0.7, -- provvisorio
	kick = { shakeDegrees = 0.8, zoomDegrees = 10 }, -- provvisorio
}

-- La chiave è l'id in LuckConfig.
local SCENES: { [string]: Types.LuckScene } = {
	-- Il numero si ferma prima e l'auto recupera piano: niente attesa inutile e niente finto scatto.
	NoEvent = {
		landSeconds = 1.2, -- provvisorio
		holdSeconds = 0,
		releaseSeconds = 1.6, -- provvisorio
	},
	Tailwind = {
		look = "Gust",
		holdSeconds = 0.15, -- provvisorio
		releaseSeconds = 0.7, -- provvisorio
		kick = { shakeDegrees = 0.4, zoomDegrees = 7 }, -- provvisorio
	},
	SuperTurbo = {
		look = "Fire",
		holdSeconds = 0.15, -- provvisorio
		releaseSeconds = 0.7, -- provvisorio
		kick = { shakeDegrees = 1.2, zoomDegrees = 12 }, -- provvisorio
	},
	-- Si resta vicini un po' di più: bisogna vedere le bombole che escono dal cofano.
	MegaNitro = {
		look = "Nitro",
		holdSeconds = 0.9, -- provvisorio
		releaseSeconds = 0.9, -- provvisorio
		kick = { shakeDegrees = 1.6, zoomDegrees = 16 }, -- provvisorio
	},
}

return {
	DEFAULT_SCENE = DEFAULT_SCENE,
	SCENES = SCENES,

	-- Il rallentatore: quanta della strada fatta non si vede subito, da 0 a 1.
	SLOW_MOTION_HOLD = 0.65, -- provvisorio

	-- La telecamera: in quanto tempo si avvicina all'auto e in quanto passa davanti al cofano.
	CLOSE_IN_SECONDS = 0.4, -- provvisorio
	HOOD_IN_SECONDS = 0.35, -- provvisorio

	-- Il numero che gira. Parte con poche cifre; oltre questa parte della suspense ci sono tutte e si
	-- fermano una alla volta, da sinistra.
	FIRST_DIGIT_COUNT = 2, -- provvisorio
	DIGITS_SHARE = 0.65, -- provvisorio
	FAST_SPIN_SECONDS = 0.04, -- provvisorio
	SLOW_SPIN_SECONDS = 0.12, -- provvisorio
	-- Più cifre ci sono, più il numero è grande e trema.
	DIGIT_GROWTH = 0.035, -- provvisorio
	SHAKE_FIRST_DIGIT_COUNT = 5, -- provvisorio
	SHAKE_DEGREES_PER_DIGIT = 0.7, -- provvisorio
	-- Quanto si legge il numero dopo che si è fermato.
	NUMBER_SECONDS = 1.6, -- provvisorio

	-- La raffica del Vento a Favore: nastri d'aria che si avvitano attorno all'auto, da dietro in avanti.
	GUST_COUNT = 14, -- provvisorio
	GUST_LAP_SECONDS = 0.65, -- provvisorio
	GUST_START_Z = 32, -- provvisorio
	GUST_TRAVEL_STUDS = 100, -- provvisorio
	-- Restano nella corsia dell'auto e non le passano attraverso.
	GUST_MIN_RADIUS = 5, -- provvisorio
	GUST_MAX_RADIUS = 7.5, -- provvisorio

	-- Le bombole del Mega Nitro.
	BOTTLE_POP_SECONDS = 0.45, -- provvisorio
	BOTTLE_TILT_DEGREES = 32, -- provvisorio
	BOTTLE_HIDE_SECONDS = 0.3, -- provvisorio
}

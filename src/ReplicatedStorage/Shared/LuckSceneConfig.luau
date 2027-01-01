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

-- Tramonto di fuoco per il razzo, notte viola per il portale. Poca foschia: si deve vedere lontano.
local ROCKET_SKY: Types.SkyLook = {
	skyLowHex = "#FF5A2E", -- provvisorio
	skyHighHex = "#2A0A3C", -- provvisorio
	skyOpacity = 0.9, -- provvisorio
	brightness = 2, -- provvisorio
	ambientHex = "#B07A9A", -- provvisorio
	fogDensity = 0.05, -- provvisorio
	fogHaze = 0, -- provvisorio
	fogHex = "#5A1E3C", -- provvisorio
	fogDecayHex = "#FF7A3A", -- provvisorio
	bloomIntensity = 0.5, -- provvisorio
}
local PORTAL_SKY: Types.SkyLook = {
	skyLowHex = "#8A2BFF", -- provvisorio
	skyHighHex = "#05031A", -- provvisorio
	skyOpacity = 0.9, -- provvisorio
	brightness = 1.8, -- provvisorio
	ambientHex = "#8A7AD8", -- provvisorio
	fogDensity = 0.05, -- provvisorio
	fogHaze = 0, -- provvisorio
	fogHex = "#1A0E4A", -- provvisorio
	fogDecayHex = "#5A2BC8", -- provvisorio
	bloomIntensity = 0.6, -- provvisorio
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
	-- Il primo piano finisce prima del viaggio: si vede il razzo che arriva e si aggancia.
	CrazyRocket = {
		look = "Rocket",
		holdSeconds = 0.75, -- provvisorio
		releaseSeconds = 0.5, -- provvisorio
		kick = { shakeDegrees = 2, zoomDegrees = 18 }, -- provvisorio
		travel = { introSeconds = 1.4, landingSeconds = 1.3, landingMeters = 450 }, -- provvisorio
		sky = ROCKET_SKY,
	},
	CosmicPortal = {
		look = "Portal",
		holdSeconds = 0.6, -- provvisorio
		releaseSeconds = 0.6, -- provvisorio
		kick = { shakeDegrees = 2, zoomDegrees = 18 }, -- provvisorio
		travel = { introSeconds = 1.6, landingSeconds = 1.4, landingMeters = 450 }, -- provvisorio
		sky = PORTAL_SKY,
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

	-- La raffica del Vento a Favore: un vortice di nastri d'aria che si avvita attorno all'auto e corre in
	-- avanti. Dritti, i nastri si confonderebbero con le linee della strada.
	GUST_ARM_COUNT = 3, -- provvisorio
	GUST_ARM_PIECES = 12, -- provvisorio
	-- Giri di ogni nastro da un capo all'altro.
	GUST_ARM_TURNS = 1.5, -- provvisorio
	GUST_LAP_SECONDS = 0.8, -- provvisorio
	GUST_START_Z = 14, -- provvisorio
	GUST_TRAVEL_STUDS = 56, -- provvisorio
	-- Attorno all'auto, dentro la sua corsia.
	GUST_RADIUS = 5.6, -- provvisorio
	GUST_CENTER_HEIGHT = 4, -- provvisorio
	GUST_FADE_SECONDS = 0.2, -- provvisorio

	-- Le bombole del Mega Nitro.
	BOTTLE_POP_SECONDS = 0.45, -- provvisorio
	BOTTLE_TILT_DEGREES = 32, -- provvisorio
	BOTTLE_HIDE_SECONDS = 0.3, -- provvisorio

	-- Gli eventi molto rari. Da questa parte della suspense il cielo cambia e la musica si ferma; dopo il
	-- viaggio il cielo torna quello della zona.
	SKY_FIRST_SHARE = 0.35, -- provvisorio
	SKY_BACK_SECONDS = 0.7, -- provvisorio
	-- Quanto si guarda ancora un avversario dopo che è arrivato, e quanto si legge il proprio numero prima.
	WATCH_AFTER_SECONDS = 1, -- provvisorio
	OWN_NUMBER_SECONDS = 1, -- provvisorio
	-- Con meno viaggio di così ancora da vedere non si inizia a guardare: sarebbe solo un lampo.
	WATCH_MIN_SECONDS = 1, -- provvisorio

	-- Il razzo: arriva da dietro, si aggancia al tetto e dopo l'atterraggio se ne va da solo.
	ROCKET_DOCK_SECONDS = 0.55, -- provvisorio
	ROCKET_START_Z = 70, -- provvisorio
	ROCKET_START_HEIGHT = 12, -- provvisorio
	-- Quando si stacca, dove 0 è il ritorno sulla strada e 1 l'arrivo.
	ROCKET_LEAVE_SHARE = 0.45, -- provvisorio
	ROCKET_LEAVE_SPEED = 160, -- provvisorio
	-- L'auto agganciata: quanto si alza e sbanda, e da che altezza ricade.
	ROCKET_LIFT_STUDS = 4, -- provvisorio
	ROCKET_ROLL_DEGREES = 14, -- provvisorio
	-- L'inseguimento: il razzo trascina l'auto sulla strada. A ogni rimbalzo un'acrobazia; l'ultimo salto resta a
	-- metà, e da lassù si ricade all'arrivo.
	ROCKET_HOPS = 6, -- provvisorio
	ROCKET_HOP_STUDS = 24, -- provvisorio
	-- Quanto sbanda di lato, e quante volte va da una parte all'altra.
	ROCKET_SWERVE_STUDS = 7, -- provvisorio
	ROCKET_SWERVES = 3, -- provvisorio

	-- Il portale: si apre davanti all'auto e le viene incontro.
	PORTAL_RADIUS = 15, -- provvisorio
	PORTAL_CENTER_HEIGHT = 12, -- provvisorio
	PORTAL_START_Z = -140, -- provvisorio
	PORTAL_OPEN_SECONDS = 0.45, -- provvisorio
	PORTAL_CLOSE_SECONDS = 0.8, -- provvisorio
	PORTAL_RING_PIECES = 16, -- provvisorio
	PORTAL_ARM_COUNT = 3, -- provvisorio
	PORTAL_ARM_PIECES = 5, -- provvisorio
	PORTAL_TURNS_PER_SECOND = 0.6, -- provvisorio

	-- Il tunnel dietro il portale. Anelli, strisce e pianeti scorrono a una velocità loro: a quella vera dell'auto
	-- farebbero solo sfarfallio.
	TUNNEL_RADIUS = 30, -- provvisorio
	TUNNEL_LENGTH = 1000, -- provvisorio
	-- Sta sopra la strada: archi, cartelli e modelli ai lati non devono spuntare dentro.
	TUNNEL_LIFT_STUDS = 90, -- provvisorio
	TUNNEL_WALLS = 12,
	TUNNEL_RING_COUNT = 9, -- provvisorio
	TUNNEL_RING_GAP = 95, -- provvisorio
	TUNNEL_RING_SPEED = 430, -- provvisorio
	TUNNEL_STREAK_COUNT = 14, -- provvisorio
	TUNNEL_STREAK_SPEED = 1100, -- provvisorio
	TUNNEL_PLANET_COUNT = 6, -- provvisorio
	TUNNEL_PLANET_SPEED = 330, -- provvisorio
	-- Ogni pianeta sfiora l'auto: gradi tra i due quando si incrociano.
	TUNNEL_PLANET_NEAR_DEGREES = 40, -- provvisorio
	TUNNEL_PLANET_FAR_DEGREES = 110, -- provvisorio
	-- Quanto l'auto sta staccata dalla parete, e di quanti gradi ci sale oscillando prima e dopo il giro completo.
	TUNNEL_RIDE_STUDS = 3, -- provvisorio
	TUNNEL_FIRST_SWING_DEGREES = 105, -- provvisorio
	TUNNEL_LAST_SWING_DEGREES = 80, -- provvisorio
}

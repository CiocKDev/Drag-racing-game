--!strict
-- Tutti gli audio del gioco, con la loro licenza (GDD 11.3). Gli altri Config li indicano per nome.
-- volume porta ogni audio alla stessa forza: gli originali sono registrati a livelli molto diversi.

local Types = require("./Types")

-- Audio pubblicati da Roblox e liberi in ogni esperienza: account "Roblox" e gruppo "Roblox Resources".
local ROBLOX = "Roblox"
-- Librerie che Roblox concede in licenza a tutte le esperienze: account "APMOfficial" (musica) e
-- "ProSoundEffects" (effetti).
local APM = "APM Music"
local PSE = "Pro Sound Effects"

-- Registrazioni continue: il primo e l'ultimo secondo sfumano e non vanno ripetuti.
local LOOP_MARGIN_SECONDS = 1

-- Il motore di ogni auto; quale usa lo dice engineSound in CarConfig.
local ENGINES: { [string]: Types.SoundAsset } = {
	Classic = { id = 80317022777602, title = "Car-Engine-Loop", license = ROBLOX, volume = 1 },
	GoKart = {
		id = 9112787430,
		title = "Go Kart Engine Constant 1",
		license = PSE,
		volume = 1, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Cart = {
		id = 9112786418,
		title = "Gas Powered Cart 1",
		license = PSE,
		volume = 1.15, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Electric = {
		id = 9125767616,
		title = "Pod Idle Or Cruising Low Speed Constant",
		license = PSE,
		volume = 0.8, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Hover = {
		id = 9117728939,
		title = "Pod Idle Or Cruising 1",
		license = PSE,
		volume = 0.85, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Frozen = {
		id = 9125767783,
		title = "Pod Idle Or Cruising Medium Speed Constant",
		license = PSE,
		volume = 1, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Muscle = {
		id = 9112787519,
		title = "Go Kart Exhaust Constant 1",
		license = PSE,
		volume = 0.4, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Bouncy = {
		id = 9125767429,
		title = "Pod Idle Or Cruising Low Speed Constant",
		license = PSE,
		volume = 0.8, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Beast = {
		id = 9112782019,
		title = "Formula One Race Car 1",
		license = PSE,
		volume = 0.4, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Propeller = {
		id = 9125784565,
		title = "Power Throb Electric Beating Propeller Whir",
		license = PSE,
		volume = 0.7, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Digital = {
		id = 9125767459,
		title = "Pod Idle Or Cruising Fast Speed Constant",
		license = PSE,
		volume = 0.85, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
	Rocket = {
		id = 9119386548,
		title = "Spacecraft Engine Idle Constant Mild Roar 1",
		license = PSE,
		volume = 1.2, -- provvisorio
		loopMargin = LOOP_MARGIN_SECONDS,
	},
}

-- Suoni brevi della corsa.
local EFFECTS: { [string]: Types.SoundAsset } = {
	-- Accelerazione che riparte a ogni marcia, sopra il motore di fondo.
	Gear = { id = 124958986496512, title = "Engine-Accelerate", license = ROBLOX, volume = 0.4 }, -- provvisorio
	Burned = { id = 87646813759701, title = "Engine-Stop", license = ROBLOX, volume = 0.6 }, -- provvisorio
	-- Tonfo sordo.
	Miss = { id = 17208353912, title = "Roblox GUI - Negative", license = ROBLOX, volume = 0.7 }, -- provvisorio
	-- Colpo caldo.
	Hit = {
		id = 16480567946,
		title = "Pinball_Bumper_Weighted_Click_01",
		license = ROBLOX,
		volume = 0.35, -- provvisorio
	},
	-- Campana morbida, che si aggiunge al colpo dei click perfetti.
	Perfect = {
		id = 16480570385,
		title = "Pinball_Bumper_Low_Bells_05",
		license = ROBLOX,
		volume = 0.2, -- provvisorio
	},
	-- Fanfara breve.
	Record = { id = 12222253, title = "victory.wav", license = ROBLOX, volume = 0.35 }, -- provvisorio
}

-- Il suono dell'attrazione di ogni zona; quale usa lo dice sound in ZoneConfig.
local ATTRACTIONS: { [string]: Types.SoundAsset } = {
	SkyWhale = {
		id = 9120589380,
		title = "Water Splash Jumping In Pool Huge Spray 1",
		license = PSE,
		volume = 0.8, -- provvisorio
	},
}

-- Il suono di ogni livello di fortuna; quale usa lo dice sound in LuckConfig.
local EVENTS: { [string]: Types.SoundAsset } = {
	Wind = {
		id = 12222095,
		title = "Rocket whoosh 01.wav",
		license = ROBLOX,
		volume = 0.5, -- provvisorio
		pitch = 0.7, -- provvisorio: più basso è meno acuto
	},
	Turbo = { id = 9117982450, title = "Pyro Explosion 2", license = PSE, volume = 0.3 }, -- provvisorio
	Nitro = {
		id = 9117876720,
		title = "Power Explosions Big Heavy Searing Boom 1",
		license = PSE,
		volume = 0.45, -- provvisorio
	},
	Launch = { id = 9119394856, title = "Spaceship Blast 1", license = PSE, volume = 0.9 }, -- provvisorio
	Wave = { id = 9120610532, title = "Wave Crash 3", license = PSE, volume = 1.1 }, -- provvisorio
	Zaps = {
		id = 9118805290,
		title = "Sci- Fi Zaps 2",
		license = PSE,
		volume = 0.9, -- provvisorio
		pitch = 0.6, -- provvisorio: più basso è meno acuto
	},
	Star = {
		id = 9117876706,
		title = "Power Explosions Big Heavy Searing Boom 2",
		license = PSE,
		volume = 0.5, -- provvisorio
		pitch = 0.6, -- provvisorio
	},
	Warp = {
		id = 9126102254,
		title = "Time Warp Big Explosion Blast Boom Tonal Tail",
		license = PSE,
		volume = 0.3, -- provvisorio
	},
}

-- Le musiche; quale usa ogni zona lo dice look.music in ZoneConfig.
local MUSIC: { [string]: Types.SoundAsset } = {
	Lobby = { id = 9046863253, title = "Poolside", license = APM, volume = 2 }, -- provvisorio
	NeonCity = {
		id = 17422122997,
		title = "HR - WASSA (Instrumental)",
		license = ROBLOX,
		volume = 1, -- provvisorio
	},
	TropicalBeach = { id = 9043820105, title = "Cancun Beach", license = APM, volume = 4.5 }, -- provvisorio
	DesertCanyon = {
		id = 1839358414,
		title = "Middle Eastern Desert",
		license = APM,
		volume = 2, -- provvisorio
	},
	IceZone = { id = 1836888120, title = "Magical Ride 4 OL", license = APM, volume = 5 }, -- provvisorio
	LavaZone = {
		id = 1838627304,
		title = "Epic Rock Action (No Choir)",
		license = APM,
		volume = 2.4, -- provvisorio
	},
	CandyWorld = { id = 1842283117, title = "Jolly Pranks", license = APM, volume = 3.5 }, -- provvisorio
	DinosaurJungle = { id = 9039415816, title = "East Drums", license = APM, volume = 3 }, -- provvisorio
	UnderwaterAbyss = { id = 1836657071, title = "Underwater", license = APM, volume = 4 }, -- provvisorio
	CyberCity = { id = 9046474891, title = "Cyberpunk Universe", license = APM, volume = 2.2 }, -- provvisorio
	OuterSpace = { id = 1842597135, title = "Space Race", license = APM, volume = 2.4 }, -- provvisorio
	RainbowVoid = { id = 1840524246, title = "Angelic Choir", license = APM, volume = 7 }, -- provvisorio
	-- Si sente solo con FINE DEL MONDO.
	WorldEnd = { id = 9042909849, title = "Sol Deus - 60s", license = APM, volume = 4 }, -- provvisorio
}

local SoundConfig = {
	-- Il motore da usare se quello dell'auto non si è caricato.
	DEFAULT_ENGINE = "Classic",
	LOBBY_MUSIC = "Lobby",
	ENGINES = ENGINES,
	EFFECTS = EFFECTS,
	EVENTS = EVENTS,
	ATTRACTIONS = ATTRACTIONS,
	MUSIC = MUSIC,

	-- Volume di tutto insieme: è il primo numero da toccare se è troppo forte o troppo piano.
	MASTER_VOLUME = 0.8, -- provvisorio
	-- Attenua le frequenze acute, quelle che stancano. In decibel.
	HIGH_GAIN_DECIBELS = -8, -- provvisorio
	-- La musica sta sotto al motore.
	MUSIC_VOLUME = 0.12, -- provvisorio
	-- Quanto dura il passaggio da una musica all'altra: per questo tempo si sentono insieme.
	MUSIC_FADE_SECONDS = 1.2, -- provvisorio
	-- Una zona attraversata più in fretta di così non fa partire la sua musica: con gli eventi rari se ne
	-- passano molte in un attimo.
	MUSIC_DELAY_SECONDS = 0.4, -- provvisorio
	-- Il silenzio prima della musica di FINE DEL MONDO.
	WORLD_END_SILENCE_SECONDS = 1.2, -- provvisorio
	-- A fine corsa il suono dell'evento, se è più lungo, sfuma in questo tempo.
	EVENT_FADE_SECONDS = 1, -- provvisorio
}

function SoundConfig.getUrl(asset: Types.SoundAsset): string
	return `rbxassetid://{asset.id}`
end

return SoundConfig

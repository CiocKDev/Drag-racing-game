--!strict
-- Le zone della strada, in ordine dal via alla fine. Per aggiungerne una basta una riga qui e il
-- suo nome in Texts (ZONE_NAMES e ZONE_DESTINATIONS). Senza modules ai lati della strada non c'è niente.

local Types = require("./Types")

-- Metri di un modulo di strada: ogni zona è lunga un numero intero di moduli.
local MODULE_LENGTH = 100 -- provvisorio

-- 01 ha la partenza, 02 la monorotaia e 04 la gru gigante: 01 e 04 compaiono una volta sola. Due moduli
-- uguali stanno sempre ad almeno quattro posti di distanza.
local NEON_CITY_MODULES = {
	"NeonCity01",
	"NeonCity03",
	"NeonCity05",
	"NeonCity06",
	"NeonCity02",
	"NeonCity04",
	"NeonCity07",
	"NeonCity03",
	"NeonCity05",
	"NeonCity06",
	"NeonCity02",
	"NeonCity07",
	"NeonCity03",
	"NeonCity05",
	"NeonCity06",
}

-- 01 segue il portale e 04 ha l'onda gigante sopra la strada: compaiono una volta sola.
local TROPICAL_BEACH_MODULES = {
	"TropicalBeach01",
	"TropicalBeach02",
	"TropicalBeach03",
	"TropicalBeach05",
	"TropicalBeach06",
	"TropicalBeach07",
	"TropicalBeach08",
	"TropicalBeach02",
	"TropicalBeach03",
	"TropicalBeach04",
	"TropicalBeach05",
	"TropicalBeach06",
	"TropicalBeach07",
	"TropicalBeach08",
	"TropicalBeach02",
	"TropicalBeach03",
	"TropicalBeach05",
	"TropicalBeach06",
	"TropicalBeach07",
	"TropicalBeach08",
}

-- Da 01 a 08 si ripetono per tutta la zona. Poi la strada si dissolve, da 09 a 12, fino al monumento
-- di 13, l'ultimo modulo della mappa.
local RAINBOW_VOID_MODULE_COUNT = 134 -- provvisorio
local RAINBOW_VOID_END_MODULES = {
	"RainbowVoid09",
	"RainbowVoid10",
	"RainbowVoid11",
	"RainbowVoid12",
	"RainbowVoid09",
	"RainbowVoid10",
	"RainbowVoid11",
	"RainbowVoid12",
	"RainbowVoid09",
	"RainbowVoid10",
	"RainbowVoid11",
	"RainbowVoid12",
	"RainbowVoid13",
}
local RAINBOW_VOID_MODULES: { string } = {}
for place = 1, RAINBOW_VOID_MODULE_COUNT - #RAINBOW_VOID_END_MODULES do
	table.insert(RAINBOW_VOID_MODULES, `RainbowVoid0{(place - 1) % 8 + 1}`)
end
for _, moduleId in RAINBOW_VOID_END_MODULES do
	table.insert(RAINBOW_VOID_MODULES, moduleId)
end

local NEON_CITY_LOOK: Types.ZoneLook = {
	clockTime = 0, -- provvisorio
	skyLowHex = "#5A2F9E", -- provvisorio
	skyHighHex = "#15102B", -- provvisorio
	skyOpacity = 0, -- provvisorio
	brightness = 1.5, -- provvisorio
	ambientHex = "#8A78C8", -- provvisorio
	fogDensity = 0.26, -- provvisorio
	fogHaze = 1.6, -- provvisorio
	fogHex = "#5A2F9E", -- provvisorio
	fogDecayHex = "#C23A9A", -- provvisorio
	bloomIntensity = 0.45, -- provvisorio
	moteHexes = { "#22E6FF", "#FF3FA4" }, -- provvisorio
	moteSizeStuds = 0.7, -- provvisorio
	moteFall = 0, -- provvisorio
	music = "NeonCity",
	roadHex = "#2B2740", -- provvisorio
	groundHex = "#15102B", -- provvisorio
	lineHex = "#5A2FB8", -- provvisorio
}

-- La prima è lunga apposta: con la prima auto se ne esce solo con un evento, con le più forti basta
-- azzeccare un cambio (tests/ProgressionTest.luau).
local ZONES: { Types.ZoneData } = {
	{
		id = "NeonCity",
		length = 1500, -- provvisorio
		colorHex = "#8A4DFF", -- provvisorio
		modules = NEON_CITY_MODULES,
		look = NEON_CITY_LOOK,
	},
	{
		id = "TropicalBeach",
		length = 2000, -- provvisorio
		colorHex = "#2EC9BE", -- provvisorio
		modules = TROPICAL_BEACH_MODULES,
		look = {
			clockTime = 13, -- provvisorio
			skyLowHex = "#FFF3C4", -- provvisorio
			skyHighHex = "#3FC1F0", -- provvisorio
			skyOpacity = 0.85, -- provvisorio
			brightness = 2.6, -- provvisorio
			ambientHex = "#9FC4C8", -- provvisorio
			fogDensity = 0.22, -- provvisorio
			fogHaze = 0.8, -- provvisorio
			fogHex = "#BDEBFF", -- provvisorio
			fogDecayHex = "#7FD8E8", -- provvisorio
			bloomIntensity = 0.2, -- provvisorio
			moteHexes = { "#FFFFFF", "#FFF2A8" }, -- provvisorio
			moteSizeStuds = 0.6, -- provvisorio
			moteFall = 4, -- provvisorio
			music = "TropicalBeach",
			roadHex = "#5B6470", -- provvisorio
			groundHex = "#F2D98B", -- provvisorio
			lineHex = "#FF7F6B", -- provvisorio
		},
		portal = {
			sides = 16, -- provvisorio
			frameHex = "#F4E3B0", -- provvisorio
			glowHex = "#2EE6D6", -- provvisorio
			ornament = "Balls", -- provvisorio
			ornamentCount = 7, -- provvisorio
			ornamentHex = "#FF7F6B", -- provvisorio
		},
	},
	{
		id = "DesertCanyon",
		length = 2600, -- provvisorio
		colorHex = "#E8853A", -- provvisorio
		look = {
			clockTime = 18, -- provvisorio
			skyLowHex = "#FFB25A", -- provvisorio
			skyHighHex = "#B8432E", -- provvisorio
			skyOpacity = 0.95, -- provvisorio
			brightness = 2.2, -- provvisorio
			ambientHex = "#B07A5E", -- provvisorio
			fogDensity = 0.45, -- provvisorio
			fogHaze = 6, -- provvisorio
			fogHex = "#F2A65A", -- provvisorio
			fogDecayHex = "#D9502E", -- provvisorio
			bloomIntensity = 0.3, -- provvisorio
			moteHexes = { "#E8B878", "#FFD9A0" }, -- provvisorio
			moteSizeStuds = 0.9, -- provvisorio
			moteFall = 1, -- provvisorio
			music = "DesertCanyon",
			roadHex = "#5A4640", -- provvisorio
			groundHex = "#D9823F", -- provvisorio
			lineHex = "#FFC35A", -- provvisorio
		},
		portal = {
			sides = 8, -- provvisorio
			frameHex = "#A8502C", -- provvisorio
			glowHex = "#FFB03A", -- provvisorio
			ornament = "Cubes", -- provvisorio
			ornamentCount = 5, -- provvisorio
			ornamentHex = "#D9703A", -- provvisorio
		},
	},
	{
		id = "IceZone",
		length = 3300, -- provvisorio
		colorHex = "#B5E3FF", -- provvisorio
		look = {
			clockTime = 6.6, -- provvisorio
			skyLowHex = "#E8F4FF", -- provvisorio
			skyHighHex = "#8C7FE0", -- provvisorio
			skyOpacity = 0.9, -- provvisorio
			brightness = 1.9, -- provvisorio
			ambientHex = "#A9B8E8", -- provvisorio
			fogDensity = 0.34, -- provvisorio
			fogHaze = 1.4, -- provvisorio
			fogHex = "#CFE6FF", -- provvisorio
			fogDecayHex = "#B9A6F0", -- provvisorio
			bloomIntensity = 0.35, -- provvisorio
			moteHexes = { "#FFFFFF", "#D8F0FF" }, -- provvisorio
			moteSizeStuds = 0.8, -- provvisorio
			moteFall = 14, -- provvisorio
			music = "IceZone",
			roadHex = "#4E6078", -- provvisorio
			groundHex = "#EAF6FF", -- provvisorio
			lineHex = "#8FD8FF", -- provvisorio
		},
		portal = {
			sides = 6, -- provvisorio
			frameHex = "#CDEBFF", -- provvisorio
			glowHex = "#7FD0FF", -- provvisorio
			ornament = "Spikes", -- provvisorio
			ornamentCount = 9, -- provvisorio
			ornamentHex = "#FFFFFF", -- provvisorio
		},
	},
	{
		id = "LavaZone",
		length = 4200, -- provvisorio
		colorHex = "#C4321E", -- provvisorio
		look = {
			clockTime = 18.2, -- provvisorio
			skyLowHex = "#FF4A12", -- provvisorio
			skyHighHex = "#1A0A0A", -- provvisorio
			skyOpacity = 0.95, -- provvisorio
			brightness = 1.3, -- provvisorio
			ambientHex = "#8A4A3A", -- provvisorio
			fogDensity = 0.45, -- provvisorio
			fogHaze = 7, -- provvisorio
			fogHex = "#5A1A10", -- provvisorio
			fogDecayHex = "#FF5A1E", -- provvisorio
			bloomIntensity = 0.55, -- provvisorio
			moteHexes = { "#FF7A1E", "#FFC23A" }, -- provvisorio
			moteSizeStuds = 0.7, -- provvisorio
			moteFall = -10, -- provvisorio
			music = "LavaZone",
			roadHex = "#2A2224", -- provvisorio
			groundHex = "#3A1712", -- provvisorio
			lineHex = "#FF5A1E", -- provvisorio
		},
		portal = {
			sides = 8, -- provvisorio
			frameHex = "#2B1D1D", -- provvisorio
			glowHex = "#FF4A12", -- provvisorio
			ornament = "Spikes", -- provvisorio
			ornamentCount = 7, -- provvisorio
			ornamentHex = "#FF8A1E", -- provvisorio
		},
	},
	{
		id = "CandyWorld",
		length = 5300, -- provvisorio
		colorHex = "#FF9FD0", -- provvisorio
		look = {
			clockTime = 12, -- provvisorio
			skyLowHex = "#FFE6F4", -- provvisorio
			skyHighHex = "#FF9ACB", -- provvisorio
			skyOpacity = 0.95, -- provvisorio
			brightness = 2.4, -- provvisorio
			ambientHex = "#E0B0CC", -- provvisorio
			fogDensity = 0.26, -- provvisorio
			fogHaze = 1.2, -- provvisorio
			fogHex = "#FFD3EA", -- provvisorio
			fogDecayHex = "#B8F5DC", -- provvisorio
			bloomIntensity = 0.25, -- provvisorio
			moteHexes = { "#FF9FD0", "#A8F0D0" }, -- provvisorio
			moteSizeStuds = 1, -- provvisorio
			moteFall = 3, -- provvisorio
			music = "CandyWorld",
			roadHex = "#7A4A5E", -- provvisorio
			groundHex = "#FFC4E0", -- provvisorio
			lineHex = "#8FF0C8", -- provvisorio
		},
		portal = {
			sides = 16, -- provvisorio
			frameHex = "#FFF3DC", -- provvisorio
			glowHex = "#FF6FB5", -- provvisorio
			ornament = "Balls", -- provvisorio
			ornamentCount = 11, -- provvisorio
			ornamentHex = "#8FF0C8", -- provvisorio
		},
	},
	{
		id = "DinosaurJungle",
		length = 6600, -- provvisorio
		colorHex = "#7FB52B", -- provvisorio
		look = {
			clockTime = 9, -- provvisorio
			skyLowHex = "#E8F2A0", -- provvisorio
			skyHighHex = "#5FA046", -- provvisorio
			skyOpacity = 0.95, -- provvisorio
			brightness = 2, -- provvisorio
			ambientHex = "#7F9A5A", -- provvisorio
			fogDensity = 0.42, -- provvisorio
			fogHaze = 2, -- provvisorio
			fogHex = "#B8D88A", -- provvisorio
			fogDecayHex = "#D8D060", -- provvisorio
			bloomIntensity = 0.25, -- provvisorio
			moteHexes = { "#D8F06A", "#F5E27A" }, -- provvisorio
			moteSizeStuds = 0.5, -- provvisorio
			moteFall = -1, -- provvisorio
			music = "DinosaurJungle",
			roadHex = "#4F4A3A", -- provvisorio
			groundHex = "#5E8F2A", -- provvisorio
			lineHex = "#D8F03A", -- provvisorio
		},
		portal = {
			sides = 4, -- provvisorio
			frameHex = "#6E5A3E", -- provvisorio
			glowHex = "#C8F03A", -- provvisorio
			ornament = "Cubes", -- provvisorio
			ornamentCount = 7, -- provvisorio
			ornamentHex = "#8AA83A", -- provvisorio
		},
	},
	{
		id = "UnderwaterAbyss",
		length = 8100, -- provvisorio
		colorHex = "#1F6FD6", -- provvisorio
		look = {
			clockTime = 7, -- provvisorio
			skyLowHex = "#17A5C8", -- provvisorio
			skyHighHex = "#06235A", -- provvisorio
			skyOpacity = 1, -- provvisorio
			brightness = 1.4, -- provvisorio
			ambientHex = "#4A86B8", -- provvisorio
			fogDensity = 0.5, -- provvisorio
			fogHaze = 7, -- provvisorio
			fogHex = "#0F4A9A", -- provvisorio
			fogDecayHex = "#1FA8C8", -- provvisorio
			bloomIntensity = 0.45, -- provvisorio
			moteHexes = { "#A8F0FF", "#FF8F9F" }, -- provvisorio
			moteSizeStuds = 0.9, -- provvisorio
			moteFall = -12, -- provvisorio
			music = "UnderwaterAbyss",
			roadHex = "#1E3450", -- provvisorio
			groundHex = "#0F3A6E", -- provvisorio
			lineHex = "#3AF0E0", -- provvisorio
		},
		portal = {
			sides = 16, -- provvisorio
			frameHex = "#1F4A78", -- provvisorio
			glowHex = "#3AE0FF", -- provvisorio
			ornament = "Balls", -- provvisorio
			ornamentCount = 9, -- provvisorio
			ornamentHex = "#FF8F9F", -- provvisorio
		},
	},
	{
		id = "CyberCity",
		length = 9700, -- provvisorio
		colorHex = "#D91FC0", -- provvisorio
		look = {
			clockTime = 0, -- provvisorio
			skyLowHex = "#D91FC0", -- provvisorio
			skyHighHex = "#12061F", -- provvisorio
			skyOpacity = 0.95, -- provvisorio
			brightness = 1.5, -- provvisorio
			ambientHex = "#A050A0", -- provvisorio
			fogDensity = 0.3, -- provvisorio
			fogHaze = 1.8, -- provvisorio
			fogHex = "#2E0A3A", -- provvisorio
			fogDecayHex = "#D91FC0", -- provvisorio
			bloomIntensity = 0.5, -- provvisorio
			moteHexes = { "#A8FF2A", "#FF3AE0" }, -- provvisorio
			moteSizeStuds = 0.5, -- provvisorio
			moteFall = 30, -- provvisorio
			music = "CyberCity",
			roadHex = "#1A1420", -- provvisorio
			groundHex = "#120A1A", -- provvisorio
			lineHex = "#A8FF2A", -- provvisorio
		},
		portal = {
			sides = 4, -- provvisorio
			frameHex = "#17101F", -- provvisorio
			glowHex = "#A8FF2A", -- provvisorio
			ornament = "Cubes", -- provvisorio
			ornamentCount = 9, -- provvisorio
			ornamentHex = "#FF3AE0", -- provvisorio
		},
	},
	{
		id = "OuterSpace",
		length = 11300, -- provvisorio
		colorHex = "#2B2A6E", -- provvisorio
		look = {
			clockTime = 0, -- provvisorio
			skyLowHex = "#5A3AA8", -- provvisorio
			skyHighHex = "#07061A", -- provvisorio
			skyOpacity = 0.55, -- provvisorio
			brightness = 1.4, -- provvisorio
			ambientHex = "#6A64B0", -- provvisorio
			fogDensity = 0.08, -- provvisorio
			fogHaze = 0.2, -- provvisorio
			fogHex = "#14123A", -- provvisorio
			fogDecayHex = "#4A2A8A", -- provvisorio
			bloomIntensity = 0.45, -- provvisorio
			moteHexes = { "#FFFFFF", "#FFD86A" }, -- provvisorio
			moteSizeStuds = 0.5, -- provvisorio
			moteFall = 0, -- provvisorio
			music = "OuterSpace",
			roadHex = "#23224A", -- provvisorio
			groundHex = "#0B0A22", -- provvisorio
			lineHex = "#FFD86A", -- provvisorio
		},
		portal = {
			sides = 6, -- provvisorio
			frameHex = "#3A3A5E", -- provvisorio
			glowHex = "#FFD86A", -- provvisorio
			ornament = "Balls", -- provvisorio
			ornamentCount = 5, -- provvisorio
			ornamentHex = "#9A6AF0", -- provvisorio
		},
	},
	{
		id = "RainbowVoid",
		length = RAINBOW_VOID_MODULE_COUNT * MODULE_LENGTH,
		colorHex = "#FFF0B8", -- provvisorio
		modules = RAINBOW_VOID_MODULES,
		horizon = {
			modules = {
				"RainbowVoidFar01",
				"RainbowVoidFar02",
				"RainbowVoidFar03",
				"RainbowVoidFar04",
				"RainbowVoidFar05",
				"RainbowVoidFar06",
			},
			goal = "RainbowVoidGoal",
			skyScale = 2.6, -- provvisorio
		},
		attraction = {
			motion = "Leap",
			seconds = 5, -- provvisorio
			pauseSeconds = 1.4, -- provvisorio
			-- Sopra i laghi dello sfondo lontano: uno ogni due tratti, a metà del tratto.
			firstMeter = 250,
			everyMeters = 1000,
			aheadMeters = 1500, -- provvisorio
			sound = "SkyWhale",
			soundMoments = { 0.04, 0.79 }, -- provvisorio
		},
		look = {
			clockTime = 12, -- provvisorio
			skyLowHex = "#FFE3F6", -- provvisorio
			skyHighHex = "#8E7BFF", -- provvisorio
			skyOpacity = 0.95, -- provvisorio
			brightness = 1.7, -- provvisorio
			ambientHex = "#9C94B4", -- provvisorio
			fogDensity = 0.14, -- provvisorio
			fogHaze = 0.8, -- provvisorio
			fogHex = "#FBE6FF", -- provvisorio
			fogDecayHex = "#D9C2FF", -- provvisorio
			bloomIntensity = 0.12, -- provvisorio
			moteHexes = { "#FF5A6A", "#FFD84A", "#5AE08A", "#5AB8FF", "#C87AFF" }, -- provvisorio
			moteSizeStuds = 0.9, -- provvisorio
			moteFall = 0, -- provvisorio
			music = "RainbowVoid",
			roadHex = "#8A84A0", -- provvisorio
			groundHex = "#DCD0FA", -- provvisorio
			lineHex = "#FF7AD0", -- provvisorio
			lineHexes = {
				"#FF5A6A", -- provvisorio
				"#FF9F3F", -- provvisorio
				"#FFD84A", -- provvisorio
				"#5AE08A", -- provvisorio
				"#4AD8E8", -- provvisorio
				"#5A9BFF", -- provvisorio
				"#C87AFF", -- provvisorio
			},
		},
		portal = {
			sides = 8, -- provvisorio
			frameHex = "#FFFFFF", -- provvisorio
			glowHex = "#FF8AE0", -- provvisorio
			ornament = "Spikes", -- provvisorio
			ornamentCount = 11, -- provvisorio
			ornamentHex = "#FFD84A", -- provvisorio
		},
	},
}

local roadLength = 0
for _, zone in ZONES do
	roadLength += zone.length
end

-- Misure dei portali, in studs. L'apertura lascia libera la strada come chiede AGENTS.md: fino a 38 dal
-- centro niente sotto i 40 di altezza.
local PORTAL = {
	openingRadius = 50, -- provvisorio
	centerHeight = 30, -- provvisorio
	thickness = 8, -- provvisorio
	depth = 10, -- provvisorio
	ornamentSize = 9, -- provvisorio
	boardWidth = 64, -- provvisorio
	boardHeight = 13, -- provvisorio
}

-- Metri importanti, segnati da un arco su tutta la strada. Mai vicini a un portale.
local ARCH_METERS = { 500, 1000, 2500, 5000, 7500, 10000, 15000, 20000, 30000, 40000, 50000, 60000 } -- provvisorio

-- L'ultimo modulo è del monumento: nessuna auto ci entra, nemmeno frenando.
local LAST_STOP_METER = roadLength - MODULE_LENGTH
-- Da qui alla fine la strada si dissolve nella luce.
local DISSOLVE_START_METER = roadLength - #RAINBOW_VOID_END_MODULES * MODULE_LENGTH

local ZoneConfig = {
	LAST_STOP_METER = LAST_STOP_METER,
	DISSOLVE_START_METER = DISSOLVE_START_METER,
	ARCH_METERS = ARCH_METERS,
	PORTAL = PORTAL,
	MODULE_LENGTH = MODULE_LENGTH,
	ROAD_LENGTH = roadLength,
	ZONES = ZONES,
}

-- La zona a distance metri dal via. Prima del via vale la prima zona, oltre la fine l'ultima.
function ZoneConfig.getZoneAt(distance: number): Types.ZoneData
	return ZONES[ZoneConfig.getZoneIndexAt(distance)]
end

-- Il numero della zona a distance metri, da 1.
function ZoneConfig.getZoneIndexAt(distance: number): number
	local zoneEnd = 0
	for index, zone in ZONES do
		zoneEnd += zone.length
		if distance < zoneEnd then
			return index
		end
	end
	return #ZONES
end

-- Quanto è dissolta la strada, da 0 (intera) a 1 (sparita, dalla fine in poi).
function ZoneConfig.getDissolveShare(meter: number): number
	return math.clamp((meter - DISSOLVE_START_METER) / (roadLength - DISSOLVE_START_METER), 0, 1)
end

-- Il colore delle linee luminose di un modulo di strada.
function ZoneConfig.getLineHex(moduleIndex: number): string
	local look = ZoneConfig.getZoneAt(moduleIndex * MODULE_LENGTH).look
	local lineHexes = look.lineHexes
	return if lineHexes then lineHexes[moduleIndex % #lineHexes + 1] else look.lineHex
end

-- true se questi metri sono nell'ultima zona: chi si ferma qui entra nell'elenco in fondo alla strada.
function ZoneConfig.isLastZone(distance: number): boolean
	return ZoneConfig.getZoneIndexAt(distance) == #ZONES
end

-- I metri a cui inizia una zona.
function ZoneConfig.getZoneStart(zoneIndex: number): number
	local zoneStart = 0
	for index = 1, zoneIndex - 1 do
		zoneStart += ZONES[index].length
	end
	return zoneStart
end

-- true se a questi metri c'è un portale o un arco: porta lui la scritta con i metri.
function ZoneConfig.hasLandmark(meter: number): boolean
	if table.find(ARCH_METERS, meter) then
		return true
	end
	local zoneIndex = ZoneConfig.getZoneIndexAt(meter)
	return zoneIndex > 1 and ZoneConfig.getZoneStart(zoneIndex) == meter
end

-- Quanti modelli di ogni tipo servono per riempire i primi moduleCount moduli di una zona. Vuota se la
-- zona non esiste o non ha modelli.
function ZoneConfig.getFirstModules(zoneIndex: number, moduleCount: number): { [string]: number }
	local counts: { [string]: number } = {}
	local zone = ZONES[zoneIndex]
	if not zone then
		return counts
	end
	local firstIndex = ZoneConfig.getZoneStart(zoneIndex) / MODULE_LENGTH
	for place = 0, math.min(moduleCount, zone.length / MODULE_LENGTH) - 1 do
		local moduleId = ZoneConfig.getModuleId(firstIndex + place)
		if moduleId then
			counts[moduleId] = (counts[moduleId] or 0) + 1
		end
	end
	return counts
end

-- Il modello ai lati del modulo di strada moduleIndex, che è 0 al via. nil prima del via, oltre la fine e
-- nelle zone che non ne hanno ancora.
function ZoneConfig.getModuleId(moduleIndex: number): string?
	local startMeter = moduleIndex * MODULE_LENGTH
	if startMeter < 0 or startMeter >= roadLength then
		return nil
	end
	local zoneIndex = ZoneConfig.getZoneIndexAt(startMeter)
	local modules = ZONES[zoneIndex].modules
	if not modules then
		return nil
	end
	local place = (startMeter - ZoneConfig.getZoneStart(zoneIndex)) / MODULE_LENGTH
	return modules[place % #modules + 1]
end

return ZoneConfig

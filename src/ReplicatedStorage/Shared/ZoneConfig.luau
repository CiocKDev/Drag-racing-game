--!strict
-- Le zone della strada, in ordine dal via alla fine. Per aggiungerne una basta una riga qui e il
-- suo nome in Texts (ZONE_NAMES e ZONE_DESTINATIONS). Senza modules e look la zona resta grigia.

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

local NEON_CITY_LOOK: Types.ZoneLook = {
	clockTime = 0, -- provvisorio
	brightness = 1.5, -- provvisorio
	ambientHex = "#8A78C8", -- provvisorio
	fogDensity = 0.26, -- provvisorio
	fogHaze = 1.6, -- provvisorio
	fogHex = "#5A2F9E", -- provvisorio
	fogDecayHex = "#C23A9A", -- provvisorio
	bloomIntensity = 0.45, -- provvisorio
	moteHexes = { "#22E6FF", "#FF3FA4" }, -- provvisorio
	-- Audio di "Roblox", libero in ogni esperienza: HR - WASSA (Instrumental). Il definitivo arriva con il
	-- punto 4.5 della ROADMAP.
	musicId = "rbxassetid://17422122997", -- provvisorio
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
	{ id = "TropicalBeach", length = 2000, colorHex = "#2EC9BE" }, -- provvisorio
	{ id = "DesertCanyon", length = 2600, colorHex = "#E8853A" }, -- provvisorio
	{ id = "IceZone", length = 3300, colorHex = "#B5E3FF" }, -- provvisorio
	{ id = "LavaZone", length = 4200, colorHex = "#C4321E" }, -- provvisorio
	{ id = "CandyWorld", length = 5300, colorHex = "#FF9FD0" }, -- provvisorio
	{ id = "DinosaurJungle", length = 6600, colorHex = "#7FB52B" }, -- provvisorio
	{ id = "UnderwaterAbyss", length = 8100, colorHex = "#1F6FD6" }, -- provvisorio
	{ id = "CyberCity", length = 9700, colorHex = "#D91FC0" }, -- provvisorio
	{ id = "OuterSpace", length = 11300, colorHex = "#2B2A6E" }, -- provvisorio
	{ id = "RainbowVoid", length = 13400, colorHex = "#FFF0B8" }, -- provvisorio
}

local roadLength = 0
for _, zone in ZONES do
	roadLength += zone.length
end

local ZoneConfig = {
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

-- I metri a cui inizia una zona.
function ZoneConfig.getZoneStart(zoneIndex: number): number
	local zoneStart = 0
	for index = 1, zoneIndex - 1 do
		zoneStart += ZONES[index].length
	end
	return zoneStart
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

-- Posizione sulla mappa da 0 (via) a 1 (fine). Ogni zona occupa lo stesso spazio: in scala reale le
-- prime, le più giocate, sarebbero invisibili.
function ZoneConfig.getMapPosition(distance: number): number
	local zoneStart = 0
	for index, zone in ZONES do
		if distance < zoneStart + zone.length then
			local zoneProgress = math.max(distance - zoneStart, 0) / zone.length
			return (index - 1 + zoneProgress) / #ZONES
		end
		zoneStart += zone.length
	end
	return 1
end

return ZoneConfig

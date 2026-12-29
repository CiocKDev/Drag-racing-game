--!strict
-- Le zone della strada, in ordine dal via alla fine. Per aggiungerne una basta una riga qui e il
-- suo nome in Texts (ZONE_NAMES e ZONE_DESTINATIONS).

local Types = require("./Types")

-- Metri di un modulo di strada: ogni zona è lunga un numero intero di moduli.
local MODULE_LENGTH = 100 -- provvisorio

local ZONES: { Types.ZoneData } = {
	{ id = "NeonCity", length = 200, colorHex = "#8A4DFF" }, -- provvisorio
	{ id = "TropicalBeach", length = 300, colorHex = "#2EC9BE" }, -- provvisorio
	{ id = "DesertCanyon", length = 400, colorHex = "#E8853A" }, -- provvisorio
	{ id = "IceZone", length = 600, colorHex = "#B5E3FF" }, -- provvisorio
	{ id = "LavaZone", length = 800, colorHex = "#C4321E" }, -- provvisorio
	{ id = "CandyWorld", length = 1100, colorHex = "#FF9FD0" }, -- provvisorio
	{ id = "DinosaurJungle", length = 1500, colorHex = "#7FB52B" }, -- provvisorio
	{ id = "UnderwaterAbyss", length = 2000, colorHex = "#1F6FD6" }, -- provvisorio
	{ id = "CyberCity", length = 2700, colorHex = "#D91FC0" }, -- provvisorio
	{ id = "OuterSpace", length = 3600, colorHex = "#2B2A6E" }, -- provvisorio
	{ id = "RainbowVoid", length = 4800, colorHex = "#FFF0B8" }, -- provvisorio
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

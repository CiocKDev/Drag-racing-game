-- Controlla le zone e le corsie della strada.

local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

return {
	["ogni zona ha id e colore unici, un nome e una lunghezza in moduli interi"] = function()
		local seen: { [string]: boolean } = {}
		for _, zone in ZoneConfig.ZONES do
			assert(not seen[zone.id] and not seen[zone.colorHex], `{zone.id} è ripetuta`)
			seen[zone.id] = true
			seen[zone.colorHex] = true
			assert(string.match(zone.colorHex, "^#%x%x%x%x%x%x$"), zone.colorHex)
			assert(Texts.ZONE_NAMES[zone.id], `manca il nome di {zone.id}`)
			assert(zone.length > 0 and zone.length % ZoneConfig.MODULE_LENGTH == 0, zone.id)
		end
		assert(seen.IceZone and seen.LavaZone, "ghiaccio e lava devono esserci")
	end,

	["le zone si allungano andando avanti"] = function()
		for index = 2, #ZoneConfig.ZONES do
			local zone = ZoneConfig.ZONES[index]
			assert(zone.length > ZoneConfig.ZONES[index - 1].length, zone.id)
		end
	end,

	["getZoneAt cambia zona esattamente al confine"] = function()
		local zoneStart = 0
		for _, zone in ZoneConfig.ZONES do
			assert(ZoneConfig.getZoneAt(zoneStart) == zone)
			zoneStart += zone.length
			assert(ZoneConfig.getZoneAt(zoneStart - 0.001) == zone)
		end
		assert(zoneStart == ZoneConfig.ROAD_LENGTH)
		assert(ZoneConfig.getZoneAt(-50) == ZoneConfig.ZONES[1])
		assert(ZoneConfig.getZoneAt(zoneStart + 50) == ZoneConfig.ZONES[#ZoneConfig.ZONES])
	end,

	["le corsie sono affiancate e quella centrale è sull'origine"] = function()
		assert(RaceMath.getLaneX(RaceMath.getCenterLane()) == 0)
		assert(RaceMath.getLaneX(1) == -RaceMath.getLaneX(RaceConfig.LANE_COUNT))
		assert(RaceMath.getLaneX(2) - RaceMath.getLaneX(1) == RaceConfig.LANE_WIDTH_STUDS)
	end,
}

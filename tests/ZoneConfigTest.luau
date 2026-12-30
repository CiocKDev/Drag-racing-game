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
			assert(Texts.ZONE_DESTINATIONS[zone.id], `manca la destinazione di {zone.id}`)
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
		for index, zone in ZoneConfig.ZONES do
			assert(ZoneConfig.getZoneStart(index) == zoneStart)
			assert(ZoneConfig.getZoneIndexAt(zoneStart) == index)
			assert(ZoneConfig.getZoneAt(zoneStart) == zone)
			zoneStart += zone.length
			assert(ZoneConfig.getZoneAt(zoneStart - 0.001) == zone)
		end
		assert(zoneStart == ZoneConfig.ROAD_LENGTH)
		assert(ZoneConfig.getZoneAt(-50) == ZoneConfig.ZONES[1])
		assert(ZoneConfig.getZoneAt(zoneStart + 50) == ZoneConfig.ZONES[#ZoneConfig.ZONES])
	end,

	["ogni modulo di strada riceve il modello della sua zona, senza uguali vicini"] = function()
		assert(ZoneConfig.getModuleId(-1) == nil, "prima del via c'è la lobby")
		assert(ZoneConfig.getModuleId(ZoneConfig.ROAD_LENGTH / ZoneConfig.MODULE_LENGTH) == nil)
		for zoneIndex, zone in ZoneConfig.ZONES do
			local first = ZoneConfig.getZoneStart(zoneIndex) / ZoneConfig.MODULE_LENGTH
			local moduleCount = zone.length / ZoneConfig.MODULE_LENGTH
			for index = first, first + moduleCount - 1 do
				local moduleId = ZoneConfig.getModuleId(index)
				assert((moduleId ~= nil) == (zone.modules ~= nil), zone.id)
				for step = 1, 3 do
					local isSameZone = index + step < first + moduleCount
					if moduleId and isSameZone then
						assert(ZoneConfig.getModuleId(index + step) ~= moduleId, moduleId)
					end
				end
			end
		end
	end,

	["sulla mappa ogni zona occupa lo stesso spazio e si va sempre in avanti"] = function()
		local zoneStart = 0
		for index, zone in ZoneConfig.ZONES do
			local middle = ZoneConfig.getMapPosition(zoneStart + zone.length / 2)
			assert(math.abs(middle - (index - 0.5) / #ZoneConfig.ZONES) < 1e-9, zone.id)
			zoneStart += zone.length
		end
		local previous = -1
		for distance = 0, ZoneConfig.ROAD_LENGTH, 50 do
			local position = ZoneConfig.getMapPosition(distance)
			assert(position > previous, `{distance} m`)
			previous = position
		end
		assert(ZoneConfig.getMapPosition(-50) == 0 and ZoneConfig.getMapPosition(0) == 0)
		assert(ZoneConfig.getMapPosition(ZoneConfig.ROAD_LENGTH + 50) == 1)
	end,

	["le corsie sono affiancate e quella centrale è sull'origine"] = function()
		assert(RaceMath.getLaneX(RaceMath.getCenterLane()) == 0)
		assert(RaceMath.getLaneX(1) == -RaceMath.getLaneX(RaceConfig.LANE_COUNT))
		assert(RaceMath.getRacerLane(1, 1) == RaceMath.getCenterLane())
		assert(RaceMath.getRacerLane(1, 2) + 1 == RaceMath.getRacerLane(2, 2))
		assert(RaceMath.getRacerLane(1, RaceConfig.LANE_COUNT) == 1)
		for racerCount = 1, RaceConfig.MULTIPLAYER_MAX_RACERS do
			assert(RaceMath.getRacerLane(1, racerCount) >= 1)
			assert(RaceMath.getRacerLane(racerCount, racerCount) <= RaceConfig.LANE_COUNT)
		end
		assert(RaceMath.getLaneX(2) - RaceMath.getLaneX(1) == RaceConfig.LANE_WIDTH_STUDS)
	end,
}

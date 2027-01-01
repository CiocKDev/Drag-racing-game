-- Controlla le zone e le corsie della strada.

local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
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

	["ogni zona ha colori validi e, tranne la prima, un portale diverso dagli altri"] = function()
		local seen: { [string]: boolean } = {}
		for index, zone in ZoneConfig.ZONES do
			for name, value in zone.look :: { [string]: any } do
				if string.match(name, "Hex$") then
					assert(string.match(value, "^#%x%x%x%x%x%x$"), `{zone.id}: {name}`)
				end
			end
			assert(#zone.look.moteHexes > 0, zone.id)
			for _, colorHex in zone.look.moteHexes do
				assert(string.match(colorHex, "^#%x%x%x%x%x%x$"), zone.id)
			end
			assert(zone.look.clockTime >= 0 and zone.look.clockTime < 24, zone.id)
			local portal = zone.portal
			assert((portal ~= nil) == (index > 1), zone.id)
			if portal then
				for _, colorHex in { portal.frameHex, portal.glowHex, portal.ornamentHex } do
					assert(string.match(colorHex, "^#%x%x%x%x%x%x$"), zone.id)
				end
				assert(portal.sides >= 4 and portal.sides % 2 == 0, zone.id)
				assert(not seen[portal.glowHex], `{zone.id} ha il portale di un'altra zona`)
				seen[portal.glowHex] = true
			end
		end
	end,

	["gli archi stanno all'inizio di un modulo e lontani dai portali"] = function()
		for _, meter in ZoneConfig.ARCH_METERS do
			assert(meter > 0 and meter < ZoneConfig.ROAD_LENGTH, `{meter} m`)
			assert(meter % ZoneConfig.MODULE_LENGTH == 0, `{meter} m`)
			assert(ZoneConfig.hasLandmark(meter))
			for index = 2, #ZoneConfig.ZONES do
				local portalMeter = ZoneConfig.getZoneStart(index)
				assert(math.abs(portalMeter - meter) >= 2 * ZoneConfig.MODULE_LENGTH, `{meter} m`)
				assert(ZoneConfig.hasLandmark(portalMeter))
			end
		end
		assert(not ZoneConfig.hasLandmark(0) and not ZoneConfig.hasLandmark(100))
	end,

	["i modelli da preparare sono quelli dei primi moduli della zona"] = function()
		local counts = ZoneConfig.getFirstModules(1, 8)
		assert(counts.NeonCity01 == 1 and counts.NeonCity03 == 2 and counts.NeonCity07 == 1)
		assert(next(ZoneConfig.getFirstModules(#ZoneConfig.ZONES + 1, 8)) == nil)
		for zoneIndex, zone in ZoneConfig.ZONES do
			local total = 0
			for _, count in ZoneConfig.getFirstModules(zoneIndex, 1000) do
				total += count
			end
			assert(total == if zone.modules then zone.length / ZoneConfig.MODULE_LENGTH else 0)
		end
	end,

	["la strada si dissolve fino alla fine, e il monumento sta solo nell'ultimo modulo"] = function()
		assert(ZoneConfig.getDissolveShare(0) == 0)
		assert(ZoneConfig.getDissolveShare(ZoneConfig.DISSOLVE_START_METER) == 0)
		assert(ZoneConfig.getDissolveShare(ZoneConfig.LAST_STOP_METER) < 1)
		assert(ZoneConfig.getDissolveShare(ZoneConfig.ROAD_LENGTH) == 1)
		assert(ZoneConfig.getDissolveShare(ZoneConfig.ROAD_LENGTH + 500) == 1)
		local lastIndex = ZoneConfig.LAST_STOP_METER / ZoneConfig.MODULE_LENGTH
		for index = 0, lastIndex do
			local isMonument = ZoneConfig.getModuleId(index) == "RainbowVoid13"
			assert(isMonument == (index == lastIndex), `modulo {index}`)
		end
		-- Da dove si ferma FINE DEL MONDO la strada è costruita per altri 13 moduli: il monumento si vede.
		local worldEndMeter = ZoneConfig.ROAD_LENGTH * LuckConfig.WORLD_END_MIN_SHARE
		assert(ZoneConfig.LAST_STOP_METER - worldEndMeter <= 13 * ZoneConfig.MODULE_LENGTH)
		assert(worldEndMeter >= ZoneConfig.DISSOLVE_START_METER, "i nomi sono troppo lontani")
	end,

	["nell'ultima zona le linee cambiano colore a ogni modulo, nelle altre no"] = function()
		local first = ZoneConfig.getZoneStart(#ZoneConfig.ZONES) / ZoneConfig.MODULE_LENGTH
		for index = 0, ZoneConfig.ROAD_LENGTH / ZoneConfig.MODULE_LENGTH - 2 do
			local colorHex = ZoneConfig.getLineHex(index)
			assert(string.match(colorHex, "^#%x%x%x%x%x%x$"), colorHex)
			if index >= first then
				assert(colorHex ~= ZoneConfig.getLineHex(index + 1), `modulo {index}`)
			else
				local look = ZoneConfig.getZoneAt(index * ZoneConfig.MODULE_LENGTH).look
				assert(colorHex == look.lineHex)
			end
		end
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

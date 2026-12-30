-- Controlla le tre barre della zona: si riempiono in ordine e ripartono vuote a ogni zona.

local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")
local ZoneProgress = require("../src/ReplicatedStorage/Shared/ZoneProgress")

local function getFills(distance: number): { number }
	local _, progress = ZoneProgress.get(distance)
	local fills = {}
	for index = 1, ZoneProgress.BAR_COUNT do
		fills[index] = ZoneProgress.getFill(progress, index)
	end
	return fills
end

return {
	["in ogni zona le barre si riempiono una dopo l'altra e ripartono vuote"] = function()
		for index, zone in ZoneConfig.ZONES do
			local zoneStart = ZoneConfig.getZoneStart(index)
			for _, fill in getFills(zoneStart) do
				assert(fill == 0, zone.id)
			end
			for step = 0, 99 do
				local fills = getFills(zoneStart + zone.length * step / 100)
				for barIndex = 2, ZoneProgress.BAR_COUNT do
					assert(fills[barIndex] == 0 or fills[barIndex - 1] == 1, zone.id)
				end
			end
			local lastFills = getFills(zoneStart + zone.length - 0.01)
			assert(lastFills[ZoneProgress.BAR_COUNT] > 0.99, zone.id)
		end
	end,

	["prima del via sono vuote, oltre la fine della strada restano piene"] = function()
		assert(getFills(-50)[1] == 0)
		assert(getFills(ZoneConfig.ROAD_LENGTH + 50)[ZoneProgress.BAR_COUNT] == 1)
	end,

	["il segno sale sempre e sta in cima al colore"] = function()
		local previous = -1
		for step = 0, 300 do
			local progress = step / 300
			local position = ZoneProgress.getPosition(progress)
			assert(position > previous and position <= 1 + 1e-9)
			previous = position
		end
		assert(ZoneProgress.getPosition(0) == 0)
		assert(math.abs(ZoneProgress.getPosition(1) - 1) < 1e-9)
	end,

	["chi è in un'altra zona sta in cima o in fondo"] = function()
		local second = ZoneConfig.getZoneStart(2)
		assert(ZoneProgress.getMarkerPosition(second + 10, 1) == 1)
		assert(ZoneProgress.getMarkerPosition(second - 10, 2) == 0)
		local inside = ZoneProgress.getMarkerPosition(second + 10, 2)
		assert(inside > 0 and inside < 1)
	end,
}

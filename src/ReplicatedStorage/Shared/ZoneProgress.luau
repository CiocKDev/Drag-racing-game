--!strict
-- Le tre barre della zona in cui si corre: quanto sono piene e dove stanno i segni. Modulo puro.

local ZoneConfig = require("./ZoneConfig")

local BAR_COUNT = 3
-- Spazio tra una barra e l'altra, in parti di tutta la colonna.
local GAP = 0.025
local BAR_SIZE = (1 - GAP * (BAR_COUNT - 1)) / BAR_COUNT

local ZoneProgress = {
	BAR_COUNT = BAR_COUNT,
	BAR_SIZE = BAR_SIZE,
}

-- Il numero della zona e quanta se n'è percorsa, da 0 a 1.
function ZoneProgress.get(distance: number): (number, number)
	local zoneIndex = ZoneConfig.getZoneIndexAt(distance)
	local zoneStart = ZoneConfig.getZoneStart(zoneIndex)
	return zoneIndex, math.clamp((distance - zoneStart) / ZoneConfig.ZONES[zoneIndex].length, 0, 1)
end

-- Quanto è piena una barra, da 0 a 1: si riempiono una dopo l'altra, dalla prima in basso.
function ZoneProgress.getFill(progress: number, barIndex: number): number
	return math.clamp(progress * BAR_COUNT - (barIndex - 1), 0, 1)
end

-- L'inizio di una barra, da 0 (in basso) a 1 (in alto).
function ZoneProgress.getBarStart(barIndex: number): number
	return (barIndex - 1) * (BAR_SIZE + GAP)
end

-- Dove cade nella colonna una parte di zona: non finisce mai nello spazio tra due barre.
function ZoneProgress.getPosition(progress: number): number
	local barIndex = math.clamp(math.floor(progress * BAR_COUNT) + 1, 1, BAR_COUNT)
	return ZoneProgress.getBarStart(barIndex) + ZoneProgress.getFill(progress, barIndex) * BAR_SIZE
end

-- Dove mettere chi è a distance metri mentre si guarda la zona shownZoneIndex: chi è in una zona più
-- avanti sta in cima, chi è rimasto indietro sta in fondo.
function ZoneProgress.getMarkerPosition(distance: number, shownZoneIndex: number): number
	local zoneIndex, progress = ZoneProgress.get(distance)
	if zoneIndex ~= shownZoneIndex then
		return if zoneIndex > shownZoneIndex then 1 else 0
	end
	return ZoneProgress.getPosition(progress)
end

return ZoneProgress

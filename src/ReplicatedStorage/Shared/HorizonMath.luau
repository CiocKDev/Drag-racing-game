--!strict
-- Lo sfondo lontano di una zona: quali tratti si vedono e a che distanza si mostra il traguardo.
-- Modulo puro. I modelli sono in Assets/ZoneHorizons, li posa ZoneHorizon.

local ZoneConfig = require("./ZoneConfig")

-- Metri di un tratto di sfondo: molto più lungo di un modulo di strada, perché sono pochi e larghissimi.
local CHUNK_LENGTH = 500 -- provvisorio
local CHUNKS_AHEAD = 5 -- provvisorio
-- L'ultimo tratto sale dal mare di nuvole mentre l'auto si avvicina: comparire di colpo si noterebbe.
local SUNK_STUDS = 2400 -- provvisorio
-- Il traguardo si vede dall'inizio della zona: oltre GOAL_TRUE_STUDS la distanza è accorciata, così non
-- sparisce mai, e al massimo è GOAL_FARTHEST_STUDS.
local GOAL_TRUE_STUDS = 3000 -- provvisorio
local GOAL_FARTHEST_STUDS = 6500 -- provvisorio

local HorizonMath = {
	CHUNK_LENGTH = CHUNK_LENGTH,
	CHUNK_COUNT = CHUNKS_AHEAD + 1,
}

-- Il tratto in cui si trova distance, contato dall'inizio della zona: il primo è 0.
function HorizonMath.getChunkIndex(zoneIndex: number, distance: number): number
	return math.floor((distance - ZoneConfig.getZoneStart(zoneIndex)) / CHUNK_LENGTH)
end

-- I metri a cui inizia un tratto.
function HorizonMath.getChunkStart(zoneIndex: number, chunkIndex: number): number
	return ZoneConfig.getZoneStart(zoneIndex) + chunkIndex * CHUNK_LENGTH
end

-- Di quanti studs è ancora sommerso un tratto che inizia metersAhead metri più avanti: 0 se è già emerso.
function HorizonMath.getSunkStuds(metersAhead: number): number
	local lastStart = (CHUNKS_AHEAD - 1) * CHUNK_LENGTH
	local share = math.clamp((metersAhead - lastStart) / CHUNK_LENGTH, 0, 1)
	return share * share * SUNK_STUDS
end

-- A quanti studs davanti all'auto si mostra il traguardo. Si avvicina sempre, senza mai fare salti.
function HorizonMath.getGoalStuds(realStuds: number, farthestRealStuds: number): number
	if realStuds <= GOAL_TRUE_STUDS or farthestRealStuds <= GOAL_FARTHEST_STUDS then
		return realStuds
	end
	local share = (realStuds - GOAL_TRUE_STUDS) / (farthestRealStuds - GOAL_TRUE_STUDS)
	return GOAL_TRUE_STUDS + math.min(share, 1) * (GOAL_FARTHEST_STUDS - GOAL_TRUE_STUDS)
end

return HorizonMath

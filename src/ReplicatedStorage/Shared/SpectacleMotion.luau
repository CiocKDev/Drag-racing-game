--!strict
-- Dove stanno, istante per istante, i pezzi degli effetti che riempiono lo schermo: linee di velocità,
-- frammenti del cartello del record, pioggia di monete e vento sui pali. Modulo puro. Posizioni in studs.

local LINE_COUNT = 26 -- provvisorio
-- Le linee girano attorno all'auto, mai davanti: più vicino coprirebbero la corsia.
local LINE_MIN_RADIUS = 14 -- provvisorio
local LINE_RADIUS_RANGE = 14 -- provvisorio
local LINE_CENTER_HEIGHT = 4
local LINE_MIN_HEIGHT = 1.5
-- Da dove nascono davanti all'auto a dove spariscono, dietro la telecamera.
local LINE_START_Z = -150 -- provvisorio
local LINE_TRAVEL_STUDS = 190 -- provvisorio
local LINE_MIN_STUDS = 12 -- provvisorio
local LINE_MAX_STUDS = 40 -- provvisorio

local SHARD_COLUMNS = 6
local SHARD_ROWS = 2
local SHARD_SECONDS = 1.2 -- provvisorio
local SHARD_STUDS = 3.5 -- provvisorio
local SHARD_FALL = 30 -- provvisorio

local COIN_COUNT = 36 -- provvisorio
local COIN_HALF_WIDTH = 18 -- provvisorio
local COIN_START_HEIGHT = 30 -- provvisorio
local COIN_FALL_SECONDS = 1.4 -- provvisorio
local COIN_TURNS_PER_SECOND = 1.5 -- provvisorio
-- Quanto durano le monete e i fuochi d'artificio di una vittoria.
local VICTORY_SECONDS = 5 -- provvisorio

-- Il vento dell'auto piega ciò che sta a bordo strada già prima che arrivi: dopo non si vedrebbe, perché
-- la telecamera è appena dietro.
local WIND_DEGREES = 38 -- provvisorio
local WIND_AHEAD_METERS = 40 -- provvisorio
local WIND_BEHIND_METERS = 25 -- provvisorio

local SpectacleMotion = {
	LINE_COUNT = LINE_COUNT,
	SHARD_COUNT = SHARD_COLUMNS * SHARD_ROWS,
	SHARD_SECONDS = SHARD_SECONDS,
	SHARD_STUDS = SHARD_STUDS,
	COIN_COUNT = COIN_COUNT,
	VICTORY_SECONDS = VICTORY_SECONDS,
	WIND_DEGREES = WIND_DEGREES,
}

-- Un numero da 0 a 1 sempre uguale per lo stesso indice, ben sparso: sembra a caso.
local function getSpread(index: number, step: number): number
	return index * step % 1
end

-- Centro di una linea di velocità rispetto all'asfalto sotto l'auto, e la sua lunghezza; nil se a questa
-- forza non si vede. travel cresce di 1 a ogni giro; strength va da 0 a 1.
function SpectacleMotion.getSpeedLine(
	index: number,
	travel: number,
	strength: number
): (number?, number, number, number)
	if index > math.ceil(strength * LINE_COUNT) then
		return nil, 0, 0, 0
	end
	local turns = travel + getSpread(index, 0.5698)
	-- A ogni giro rinasce in un altro punto.
	local seed = index + math.floor(turns) * 7
	local angle = math.pi * (1.2 * getSpread(seed, 0.618) - 0.1)
	local radius = LINE_MIN_RADIUS + LINE_RADIUS_RANGE * getSpread(seed, 0.7549)
	return math.cos(angle) * radius,
		math.max(LINE_CENTER_HEIGHT + math.sin(angle) * radius, LINE_MIN_HEIGHT),
		LINE_START_Z + LINE_TRAVEL_STUDS * (turns % 1),
		LINE_MIN_STUDS + (LINE_MAX_STUDS - LINE_MIN_STUDS) * strength
end

-- Dove vola un frammento del cartello, rispetto al centro dell'esplosione, e di quanti radianti è girato.
function SpectacleMotion.getShard(index: number, seconds: number): (number, number, number, number)
	local column = (index - 1) % SHARD_COLUMNS - (SHARD_COLUMNS - 1) / 2
	local row = math.floor((index - 1) / SHARD_COLUMNS) - (SHARD_ROWS - 1) / 2
	local riseSpeed = 6 + 10 * getSpread(index, 0.618)
	return column * SHARD_STUDS * (1 + 1.5 * seconds),
		row * SHARD_STUDS + riseSpeed * seconds - SHARD_FALL * seconds ^ 2 / 2,
		10 * seconds,
		(3 + 6 * getSpread(index, 0.7549)) * seconds
end

-- Dove cade una moneta rispetto all'asfalto sotto l'auto, e di quanti radianti è girata; nil se non si vede.
function SpectacleMotion.getCoin(index: number, seconds: number): (number?, number, number, number)
	-- Anche con infinito, quando nessuno ha ancora vinto: sotto darebbe NaN.
	if seconds >= VICTORY_SECONDS then
		return nil, 0, 0, 0
	end
	local fallingSeconds = seconds - getSpread(index, 0.618) * COIN_FALL_SECONDS
	local lap = math.floor(fallingSeconds / COIN_FALL_SECONDS)
	-- Nessuna moneta sparisce a mezz'aria: quelle che non farebbero in tempo a cadere non partono.
	if lap < 0 or seconds - fallingSeconds + (lap + 1) * COIN_FALL_SECONDS > VICTORY_SECONDS then
		return nil, 0, 0, 0
	end
	local progress = fallingSeconds / COIN_FALL_SECONDS - lap
	local seed = index + lap * 5
	return COIN_HALF_WIDTH * (2 * getSpread(seed, 0.7549) - 1),
		COIN_START_HEIGHT * (1 - progress ^ 1.4),
		6 - 36 * getSpread(seed, 0.5698),
		(getSpread(index, 0.7549) + seconds * COIN_TURNS_PER_SECOND) * 2 * math.pi
end

-- Di quanti gradi si piega ciò che sta metersAhead metri davanti all'auto. strength va da 0 a 1.
function SpectacleMotion.getWindDegrees(metersAhead: number, strength: number): number
	local reach = if metersAhead >= 0 then WIND_AHEAD_METERS else WIND_BEHIND_METERS
	local closeness = math.max(1 - math.abs(metersAhead) / reach, 0)
	return WIND_DEGREES * strength * closeness ^ 1.5
end

return SpectacleMotion

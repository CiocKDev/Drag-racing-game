--!strict
-- Formule della gara, uguali su server e client. Modulo puro: tempi e click arrivano come parametri.

local RaceConfig = require("./RaceConfig")
local Types = require("./Types")

local STEP_SECONDS = 1 / 60
local TOTAL_STEPS = math.round(RaceConfig.DURATION_SECONDS / STEP_SECONDS)

local RaceMath = {
	STUDS_PER_METER = 3, -- provvisorio
}

local function createRun(targetSpeed: number): Types.Run
	return {
		targetSpeed = targetSpeed,
		stepCount = 0,
		speed = 0,
		distance = 0,
	}
end

local function stepRun(run: Types.Run)
	local previousSpeed = run.speed
	run.speed += (run.targetSpeed - run.speed) * STEP_SECONDS / RaceConfig.ACCELERATION_SECONDS
	run.distance += (previousSpeed + run.speed) / 2 * STEP_SECONDS
	run.stepCount += 1
end

local function advanceToStep(run: Types.Run, stepCount: number)
	while run.stepCount < stepCount do
		stepRun(run)
	end
end

-- La distanza è proporzionale alla velocità: basta sapere quanto si fa puntando a 1 m/s.
local function getDistancePerSpeed(): number
	local run = createRun(1)
	advanceToStep(run, TOTAL_STEPS)
	return run.distance
end

local DISTANCE_PER_SPEED = getDistancePerSpeed()

-- Quanto la precisione moltiplica la fortuna: START_MAX_BOOST al momento esatto, 1 fuori portata.
local function getBoost(errorSeconds: number): number
	local closeness = math.clamp(1 - errorSeconds / RaceConfig.HOLD_RANGE_SECONDS, 0, 1)
	return RaceConfig.START_MAX_BOOST ^ (closeness ^ RaceConfig.BOOST_SHARPNESS)
end

function RaceMath.isEngineBurned(holdSeconds: number): boolean
	return holdSeconds >= RaceConfig.BURN_HOLD_SECONDS
end

-- Decide la partenza di chi tiene premuto: holdSeconds va dalla pressione al verde
-- (o al momento in cui il motore si brucia). Il rilascio dopo il verde non conta.
-- randomValue è un numero casuale tra 0 compreso e 1 escluso.
function RaceMath.judgeStart(holdSeconds: number, randomValue: number): Types.StartResult
	if RaceMath.isEngineBurned(holdSeconds) then
		return { rarity = RaceConfig.MIN_RARITY, hasStarted = false, isBurned = true }
	end
	local boost = getBoost(math.abs(holdSeconds - RaceConfig.IDEAL_HOLD_SECONDS))
	-- 1 / (1 - casuale) è quasi sempre piccolo e ogni tanto enorme: è la parte di fortuna.
	local score = boost / (1 - randomValue)
	local rarity = RaceConfig.MIN_RARITY * score ^ RaceConfig.RARITY_GROWTH
	rarity = math.min(rarity, RaceConfig.MAX_CLICK_RARITY)
	return { rarity = rarity, hasStarted = true, isBurned = false }
end

-- Partenza di chi al verde non sta tenendo premuto.
function RaceMath.getMissedStart(): Types.StartResult
	return { rarity = RaceConfig.MIN_RARITY, hasStarted = false, isBurned = false }
end

-- Ogni volta che la rarità si moltiplica per 10 la velocità cresce della stessa quantità.
function RaceMath.getSpeedFactor(rarity: number): number
	local minRarity = RaceConfig.MIN_RARITY
	local progress = math.log(rarity / minRarity)
		/ math.log(RaceConfig.RARITY_AT_POTENTIAL / minRarity)
	return RaceConfig.MIN_SPEED_FACTOR + (1 - RaceConfig.MIN_SPEED_FACTOR) * progress
end

function RaceMath.newRun(car: Types.CarData, startResult: Types.StartResult): Types.Run
	local topSpeed = car.potential / DISTANCE_PER_SPEED
	local factor = if startResult.hasStarted then RaceMath.getSpeedFactor(startResult.rarity) else 0
	return createRun(topSpeed * factor)
end

-- Porta la corsa a elapsedSeconds dal verde, a passi fissi: il risultato non dipende dagli FPS.
function RaceMath.advance(run: Types.Run, elapsedSeconds: number)
	if elapsedSeconds >= RaceConfig.DURATION_SECONDS then
		advanceToStep(run, TOTAL_STEPS)
	else
		advanceToStep(run, math.min(math.floor(elapsedSeconds / STEP_SECONDS), TOTAL_STEPS))
	end
end

-- Distanza da disegnare: aggiunge il pezzo tra un passo e l'altro e la frenata scenica finale.
-- Quella ufficiale è sempre run.distance.
function RaceMath.getVisualDistance(run: Types.Run, elapsedSeconds: number): number
	local secondsAfterFinish = elapsedSeconds - RaceConfig.DURATION_SECONDS
	if secondsAfterFinish >= 0 then
		local brakeSeconds = RaceConfig.BRAKE_SECONDS
		local brakeTime = math.min(secondsAfterFinish, brakeSeconds)
		return run.distance + run.speed * (brakeTime - brakeTime ^ 2 / (2 * brakeSeconds))
	end
	local leftoverSeconds = elapsedSeconds - run.stepCount * STEP_SECONDS
	return run.distance + run.speed * math.clamp(leftoverSeconds, 0, STEP_SECONDS)
end

-- Quante luci gialle sono accese quando mancano secondsToGreen secondi al verde.
function RaceMath.getLitYellowCount(secondsToGreen: number): number
	local lightCount = RaceConfig.YELLOW_LIGHT_COUNT
	local intervalsLeft = math.ceil(secondsToGreen / RaceConfig.LIGHT_INTERVAL_SECONDS)
	return math.clamp(lightCount + 1 - intervalsLeft, 0, lightCount)
end

-- Posizione sull'asse Z: la strada è centrata sull'origine e si corre verso -Z.
function RaceMath.getRoadZ(distance: number): number
	return (RaceConfig.ROAD_LENGTH / 2 - distance) * RaceMath.STUDS_PER_METER
end

return RaceMath

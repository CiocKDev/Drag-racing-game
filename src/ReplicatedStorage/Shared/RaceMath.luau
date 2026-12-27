--!strict
-- Formule della gara, uguali su server e client. Modulo puro: tempi e click arrivano come parametri.

local RaceConfig = require("./RaceConfig")
local Types = require("./Types")

local STEP_SECONDS = 1 / 60
local TOTAL_STEPS = math.round(RaceConfig.DURATION_SECONDS / STEP_SECONDS)

local RaceMath = {
	STUDS_PER_METER = 3, -- provvisorio
}

local function createRun(targetSpeed: number, departDelay: number): Types.Run
	return {
		departDelay = departDelay,
		targetSpeed = targetSpeed,
		stepCount = 0,
		speed = 0,
		distance = 0,
	}
end

local function stepRun(run: Types.Run)
	-- Il passo in cui l'auto parte conta solo in parte: così il ritardo non viene arrotondato.
	local stepEnd = (run.stepCount + 1) * STEP_SECONDS
	local activeSeconds = math.clamp(stepEnd - run.departDelay, 0, STEP_SECONDS)
	local previousSpeed = run.speed
	run.speed += (run.targetSpeed - run.speed) * activeSeconds / RaceConfig.ACCELERATION_SECONDS
	run.distance += (previousSpeed + run.speed) / 2 * activeSeconds
	run.stepCount += 1
end

local function advanceToStep(run: Types.Run, stepCount: number)
	while run.stepCount < stepCount do
		stepRun(run)
	end
end

-- La distanza è proporzionale alla velocità: basta sapere quanto si fa a 1 m/s con partenza perfetta.
local function getPerfectDistancePerSpeed(): number
	local run = createRun(1, 0)
	advanceToStep(run, TOTAL_STEPS)
	return run.distance
end

local PERFECT_DISTANCE_PER_SPEED = getPerfectDistancePerSpeed()

-- Giudica la partenza. offsetSeconds = istante del click - istante del verde (negativo = in anticipo).
function RaceMath.judgeStart(offsetSeconds: number): Types.StartResult
	if offsetSeconds >= RaceConfig.AUTO_START_SECONDS then
		return RaceMath.getAutomaticStart()
	end

	local windows = RaceConfig.START_WINDOWS
	local distanceFromGreen = math.abs(offsetSeconds)
	local judgment: Types.Judgment = "Bad"
	if distanceFromGreen <= windows.Perfect then
		judgment = "Perfect"
	elseif distanceFromGreen <= windows.Great then
		judgment = "Great"
	elseif distanceFromGreen <= windows.Good then
		judgment = "Good"
	end

	return {
		judgment = judgment,
		-- Anche chi anticipa si muove solo al verde.
		departDelay = math.max(offsetSeconds, 0),
		isBurned = judgment == "Bad" and offsetSeconds < 0,
		isAutomatic = false,
	}
end

function RaceMath.getAutomaticStart(): Types.StartResult
	return {
		judgment = "Bad",
		departDelay = RaceConfig.AUTO_START_SECONDS,
		isBurned = false,
		isAutomatic = true,
	}
end

function RaceMath.newRun(car: Types.CarData, startResult: Types.StartResult): Types.Run
	local topSpeed = car.potential / PERFECT_DISTANCE_PER_SPEED
	local targetSpeed = topSpeed * RaceConfig.START_FACTORS[startResult.judgment]
	return createRun(targetSpeed, startResult.departDelay)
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

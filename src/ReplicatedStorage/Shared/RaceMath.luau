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

type Windows = { Perfect: number, Great: number, Good: number }

local function getJudgment(errorSeconds: number, windows: Windows): Types.Judgment
	if errorSeconds <= windows.Perfect then
		return "Perfect"
	elseif errorSeconds <= windows.Great then
		return "Great"
	elseif errorSeconds <= windows.Good then
		return "Good"
	end
	return "Bad"
end

function RaceMath.isEngineBurned(holdSeconds: number): boolean
	return holdSeconds >= RaceConfig.BURN_HOLD_SECONDS
end

-- Giudica la partenza quando il tasto viene lasciato (o il motore si brucia).
-- releaseOffsetSeconds = istante del rilascio - istante del verde (negativo = in anticipo).
-- Restituisce nil se il rilascio è troppo in anticipo: la carica si perde e si può riprovare.
function RaceMath.judgeStart(holdSeconds: number, releaseOffsetSeconds: number): Types.StartResult?
	local isBurned = RaceMath.isEngineBurned(holdSeconds)
	if not isBurned and releaseOffsetSeconds < -RaceConfig.EARLY_RELEASE_SECONDS then
		return nil
	end

	local departDelay = math.max(releaseOffsetSeconds, 0)
	local judgment: Types.Judgment = "Bad"
	if not isBurned then
		-- Contano sia la carica sia la prontezza: vale il giudizio peggiore dei due.
		local holdError = math.abs(holdSeconds - RaceConfig.IDEAL_HOLD_SECONDS)
		local holdJudgment = getJudgment(holdError, RaceConfig.HOLD_WINDOWS)
		local releaseJudgment =
			getJudgment(math.abs(releaseOffsetSeconds), RaceConfig.RELEASE_WINDOWS)
		local factors = RaceConfig.START_FACTORS
		judgment = if factors[holdJudgment] < factors[releaseJudgment]
			then holdJudgment
			else releaseJudgment
	end

	return {
		judgment = judgment,
		departDelay = departDelay,
		isBurned = isBurned,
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
	local factor = if startResult.isBurned
		then 0
		else RaceConfig.START_FACTORS[startResult.judgment]
	return createRun(topSpeed * factor, startResult.departDelay)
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

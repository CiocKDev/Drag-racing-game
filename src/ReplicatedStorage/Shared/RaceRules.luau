--!strict
-- Decide se partenza e click ricevuti da un client valgono. Modulo puro: lo usa il server, e sta
-- in Shared perché i test possano provarlo. I valori ricevuti sono unknown: può arrivare di tutto.

local LuckConfig = require("./LuckConfig")
local RaceConfig = require("./RaceConfig")
local RaceMath = require("./RaceMath")
local Types = require("./Types")

local RaceRules = {}

local function toFiniteNumber(value: unknown): number?
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return nil
	end
	return value
end

local function isOnTime(happenedAt: number, now: number): boolean
	return happenedAt <= now + RaceConfig.CLOCK_TOLERANCE_SECONDS
		and happenedAt >= now - RaceConfig.MAX_CLICK_DELAY_SECONDS
end

local function setStart(racer: Types.Racer, startResult: Types.StartResult, decidedAt: number)
	racer.run = RaceMath.newRun(racer.car, startResult)
	racer.isBurned = startResult.isBurned
	racer.finishAt = if startResult.hasStarted
		then racer.greenAt + RaceConfig.DURATION_SECONDS
		else decidedAt + RaceConfig.FAILED_START_SECONDS
end

function RaceRules.newRacer(car: Types.CarData, greenAt: number): Types.Racer
	return {
		car = car,
		greenAt = greenAt,
		run = nil,
		isBurned = false,
		finishAt = math.huge,
		luckResult = nil,
	}
end

-- Esito della partenza e istante in cui si è deciso. releasedAt è nil se il tasto era ancora premuto.
-- Lo usano server e client, così non possono dare due esiti diversi.
function RaceRules.judgeHold(
	greenAt: number,
	pressedAt: number,
	releasedAt: number?,
	randomValue: number
): (Types.StartResult, number)
	local heldUntil = math.min(releasedAt or greenAt, greenAt)
	local holdSeconds = heldUntil - pressedAt
	if RaceMath.isEngineBurned(holdSeconds) then
		return RaceMath.judgeStart(holdSeconds, randomValue),
			pressedAt + RaceConfig.BURN_HOLD_SECONDS
	elseif heldUntil < greenAt then
		return RaceMath.getMissedStart(), heldUntil
	end
	return RaceMath.judgeStart(holdSeconds, randomValue), greenAt
end

-- Restituisce false se la partenza non vale: chi non ne manda una valida è come se non premesse.
function RaceRules.submitStart(
	racer: Types.Racer,
	pressedValue: unknown,
	releasedValue: unknown,
	now: number,
	randomValue: number
): boolean
	local pressedAt = toFiniteNumber(pressedValue)
	local releasedAt = toFiniteNumber(releasedValue)
	if racer.run or not pressedAt or (releasedValue ~= nil and not releasedAt) then
		return false
	end
	if
		pressedAt < RaceMath.getLightsAt(racer.greenAt)
		or pressedAt >= racer.greenAt
		or (releasedAt and releasedAt < pressedAt)
	then
		return false
	end
	local startResult, decidedAt =
		RaceRules.judgeHold(racer.greenAt, pressedAt, releasedAt, randomValue)
	if not isOnTime(decidedAt, now) then
		return false
	end
	setStart(racer, startResult, decidedAt)
	return true
end

function RaceRules.missStart(racer: Types.Racer)
	setStart(racer, RaceMath.getMissedStart(), racer.greenAt)
end

-- Il numero del click è la marcia che si sta lasciando: così i doppi e quelli fuori ordine non
-- tornano mai. Se il click non vale, la marcia cambierà da sola sul limitatore.
function RaceRules.submitShift(
	racer: Types.Racer,
	clickNumber: unknown,
	clickedValue: unknown,
	now: number,
	randomValue: number
): boolean
	local run = racer.run
	local clickedAt = toFiniteNumber(clickedValue)
	if not run or not clickedAt or not isOnTime(clickedAt, now) then
		return false
	end
	local elapsedSeconds = clickedAt - racer.greenAt
	RaceMath.advance(run, elapsedSeconds)
	return run.gear == clickNumber and RaceMath.shift(run, elapsedSeconds, randomValue)
end

-- Istante da cui la rarità è definitiva se non arrivano altri click validi: l'ultimo cambio e, se
-- è automatico, anche il ritardo con cui un click potrebbe ancora arrivare.
function RaceRules.getLuckDueAt(racer: Types.Racer): number
	local run = racer.run
	if not run or not run.hasStarted then
		return math.huge
	end
	local dueAt = racer.greenAt + RaceMath.getLastAutoShiftSeconds(run)
	return if RaceMath.canShift(run) then dueAt + RaceConfig.MAX_CLICK_DELAY_SECONDS else dueAt
end

-- Il momento fortuna: decide evento, rarità definitiva e punto di arrivo. Da qui i click non valgono
-- più. I due numeri casuali sono tra 0 compreso e 1 escluso. forcedEventId serve solo alle prove.
-- nil se l'auto non è partita o se è già stato deciso.
function RaceRules.decideLuck(
	racer: Types.Racer,
	sparkValue: number,
	arrivalValue: number,
	forcedEventId: string?
): Types.LuckResult?
	local run = racer.run
	if not run or not run.hasStarted or racer.luckResult then
		return nil
	end
	RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
	local event = LuckConfig.getEventForRarity(run.rarity, racer.car)
	local rarity = run.rarity
	local forcedEvent = if forcedEventId then LuckConfig.getEvent(forcedEventId) else nil
	if forcedEvent then
		event = forcedEvent
		rarity = forcedEvent.minRarity
	elseif
		sparkValue < LuckConfig.WORLD_END_CHANCE
		and RaceMath.getBestHitShare(run) >= LuckConfig.WORLD_END.minHitShare
	then
		event = LuckConfig.WORLD_END
		rarity = event.minRarity
	end
	local luckResult: Types.LuckResult = {
		eventId = event.id,
		rarity = rarity,
		distance = RaceMath.getEventDistance(event, racer.car, rarity, run.distance, arrivalValue),
	}
	racer.luckResult = luckResult
	RaceMath.applyLuck(run, luckResult)
	racer.finishAt = racer.greenAt + RaceMath.getFinishSeconds(run)
	return luckResult
end

-- Posto in classifica, da 1, e se è un pareggio. Contano i metri interi, gli stessi che si leggono; chi è
-- uscito sta dietro a tutti, anche a chi non è partito.
function RaceRules.getPlace(results: { Types.RacerResult }, index: number): (number, boolean)
	local function getScore(result: Types.RacerResult): number
		return if result.hasLeft then -1 else math.round(result.distance)
	end
	local score = getScore(results[index])
	local place, isTied = 1, false
	for otherIndex, other in results do
		local otherScore = getScore(other)
		if otherScore > score then
			place += 1
		elseif otherIndex ~= index and otherScore == score then
			isTied = true
		end
	end
	return place, isTied
end

return RaceRules

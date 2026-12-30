--!strict
-- Le ombre: controlla una corsa registrata, sceglie quelle della forza giusta e decide quanto devono
-- essere forti. Modulo puro: tempo e numeri casuali arrivano come parametri.

local CarConfig = require("./CarConfig")
local GhostConfig = require("./GhostConfig")
local LuckConfig = require("./LuckConfig")
local RaceConfig = require("./RaceConfig")
local RaceMath = require("./RaceMath")
local RaceRules = require("./RaceRules")
local Types = require("./Types")
local UpgradeConfig = require("./UpgradeConfig")

local SECONDS_PER_DAY = 86400

type Candidate = { ghost: Types.GhostRun, mismatch: number }

local GhostRun = {}

function GhostRun.getCar(ghost: Types.GhostRun): Types.CarData
	return UpgradeConfig.getUpgradedCar(CarConfig.CARS[ghost.carId], ghost.upgrades)
end

-- La corsa rifatta dai suoi click fino allo scadere, senza il momento fortuna.
local function replay(ghost: Types.GhostRun, car: Types.CarData): Types.Run
	local run = RaceMath.newRun(
		car,
		{ rarity = ghost.clicks[1].rarity, hasStarted = true, isBurned = false }
	)
	for index = 2, #ghost.clicks do
		RaceMath.replayShift(run, ghost.clicks[index].clickSeconds, ghost.clicks[index].rarity)
	end
	RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
	return run
end

-- Secondi dal verde a cui l'ombra ha finito.
function GhostRun.getFinishSeconds(ghost: Types.GhostRun): number
	local run = replay(ghost, GhostRun.getCar(ghost))
	RaceMath.applyLuck(run, ghost.luckResult)
	return RaceMath.getFinishSeconds(run)
end

local function isExpired(ghost: Types.GhostRun, now: number): boolean
	return now - ghost.recordedAt > GhostConfig.MAX_AGE_DAYS * SECONDS_PER_DAY
end

-- false se la corsa è troppo vecchia o se, dopo un aggiornamento del gioco, gli stessi click non portano
-- più agli stessi metri. Rifà tutta la corsa: va usata solo quando le ombre si caricano.
function GhostRun.isValid(ghost: Types.GhostRun, now: number): boolean
	local luckResult = ghost.luckResult
	local event = LuckConfig.getEvent(luckResult.eventId)
	if not CarConfig.CARS[ghost.carId] or not event or isExpired(ghost, now) then
		return false
	end
	local car = GhostRun.getCar(ghost)
	local run = replay(ghost, car)
	-- L'ultimo numero sposta solo l'arrivo di FINE DEL MONDO, che non diventa mai un'ombra.
	local distance = RaceMath.getEventDistance(event, car, luckResult.rarity, run.distance, 0)
	return math.abs(distance - luckResult.distance) < 0.01
end

-- true se una corsa finita può diventare un'ombra. Gli eventi rari no: sarebbero imbattibili.
function GhostRun.canRecord(luckResult: Types.LuckResult): boolean
	return luckResult.distance >= 1 and not LuckConfig.isRareEvent(luckResult.eventId)
end

-- Unisce due elenchi di corse della stessa auto: di ogni giocatore resta la più recente.
function GhostRun.merge(
	first: { Types.GhostRun },
	second: { Types.GhostRun },
	now: number
): { Types.GhostRun }
	local ghosts = {}
	for _, list in { first, second } do
		for _, ghost in list do
			table.insert(ghosts, ghost)
		end
	end
	table.sort(ghosts, function(a: Types.GhostRun, b: Types.GhostRun): boolean
		return a.recordedAt > b.recordedAt
	end)
	local merged = {}
	local owners: { [number]: boolean } = {}
	for _, ghost in ghosts do
		if #merged >= GhostConfig.RUNS_PER_CAR then
			break
		end
		if not owners[ghost.userId] and not isExpired(ghost, now) then
			owners[ghost.userId] = true
			table.insert(merged, ghost)
		end
	end
	return merged
end

-- Quanto devono essere forti gli avversari rispetto al giocatore: meno di 1 dopo delle sconfitte e nelle
-- prime gare, più di 1 dopo delle vittorie.
function GhostRun.getFactor(data: Types.PlayerData): number
	if data.rankedRaces < GhostConfig.NEWCOMER_RACES then
		return GhostConfig.NEWCOMER_FACTOR
	end
	local streak = math.clamp(data.rankedStreak, -GhostConfig.MAX_STREAK, GhostConfig.MAX_STREAK)
	return GhostConfig.STREAK_FACTORS[streak]
end

-- Metri e auto (come potenziale) degli avversari adatti a questo giocatore.
function GhostRun.getTarget(data: Types.PlayerData, car: Types.CarData): Types.GhostTarget
	local factor = GhostRun.getFactor(data)
	local share = if data.averageShare > 0 then data.averageShare else GhostConfig.DEFAULT_SHARE
	return { distance = car.potential * share * factor, potential = car.potential * factor }
end

-- Con più giocatori veri nella stessa gara, una via di mezzo.
function GhostRun.getAverageTarget(targets: { Types.GhostTarget }): Types.GhostTarget
	local distance, potential = 0, 0
	for _, target in targets do
		distance += target.distance / #targets
		potential += target.potential / #targets
	end
	return { distance = distance, potential = potential }
end

-- 0 se è proprio quella cercata; il doppio e la metà dei metri sono ugualmente lontani.
function GhostRun.getMismatch(ghost: Types.GhostRun, target: Types.GhostTarget): number
	local distanceError = math.abs(math.log(ghost.luckResult.distance / target.distance))
	local carError = math.abs(math.log(GhostRun.getCar(ghost).potential / target.potential))
	return distanceError + carError * GhostConfig.CAR_WEIGHT
end

-- Sceglie fino a count ombre, tutte di giocatori diversi. Possono essere meno, se non ce ne sono di
-- adatte. getRandom restituisce un numero tra 0 compreso e 1 escluso.
function GhostRun.pick(
	ghosts: { Types.GhostRun },
	target: Types.GhostTarget,
	count: number,
	getRandom: () -> number
): { Types.GhostRun }
	local picked = {}
	local owners: { [number]: boolean } = {}
	for index = 1, count do
		local spread = if count == 1
			then 1
			else GhostConfig.GROUP_SPREAD[(index - 1) % #GhostConfig.GROUP_SPREAD + 1]
		local spreadTarget =
			{ distance = target.distance * spread, potential = target.potential * spread }
		local candidates: { Candidate } = {}
		for _, ghost in ghosts do
			local mismatch = GhostRun.getMismatch(ghost, spreadTarget)
			if not owners[ghost.userId] and mismatch <= GhostConfig.MAX_MISMATCH then
				table.insert(candidates, { ghost = ghost, mismatch = mismatch })
			end
		end
		if #candidates > 0 then
			table.sort(candidates, function(a: Candidate, b: Candidate): boolean
				return a.mismatch < b.mismatch
			end)
			local choiceCount = math.min(#candidates, GhostConfig.CHOICE_COUNT)
			local ghost = candidates[math.floor(getRandom() * choiceCount) + 1].ghost
			owners[ghost.userId] = true
			table.insert(picked, ghost)
		end
	end
	return picked
end

-- Una corsa inventata, per test e prove in Studio: un giocatore che a ogni click sbaglia al massimo di
-- maxErrorSeconds. nil se è uscito un evento raro o se l'auto non è partita.
function GhostRun.simulate(
	userId: number,
	name: string,
	carId: string,
	maxErrorSeconds: number,
	getRandom: () -> number
): Types.GhostRun?
	local racer = RaceRules.newRacer(CarConfig.CARS[carId], 0)
	local function getError(): number
		return (getRandom() * 2 - 1) * maxErrorSeconds
	end
	local pressedAt = -RaceConfig.IDEAL_HOLD_SECONDS + getError()
	RaceRules.submitStart(racer, pressedAt, nil, 0, getRandom())
	local run = racer.run
	if not run or not run.hasStarted then
		return nil
	end
	local clicks: { Types.GhostClick } =
		{ { number = 0, clickSeconds = pressedAt, sentSeconds = 0, rarity = run.rarity } }
	while RaceMath.canShift(run) do
		local gear = run.gear
		local limitSeconds = run.gearStartSeconds + RaceMath.getGearSeconds(run)
		local clickSeconds = limitSeconds - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS + getError()
		if RaceRules.submitShift(racer, gear, clickSeconds, clickSeconds, getRandom()) then
			table.insert(clicks, {
				number = gear,
				clickSeconds = clickSeconds,
				sentSeconds = clickSeconds,
				rarity = run.rarity,
			})
		else
			RaceMath.advance(run, limitSeconds + RaceConfig.LIMITER_SECONDS)
		end
	end
	local luckSeconds = RaceRules.getLuckDueAt(racer)
	local luckResult = RaceRules.decideLuck(racer, getRandom(), getRandom())
	if not luckResult or not GhostRun.canRecord(luckResult) then
		return nil
	end
	return {
		userId = userId,
		name = name,
		carId = carId,
		upgrades = {},
		paintId = "",
		clicks = clicks,
		luckResult = luckResult,
		luckSeconds = luckSeconds,
		recordedAt = 0,
	}
end

return GhostRun

-- Controlla fin dove portano le auto: con la prima si esce dalla prima zona solo con un evento, con le
-- più forti ci si resta solo sbagliando tutto.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RaceRules = require("../src/ReplicatedStorage/Shared/RaceRules")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local GREEN_AT = 1000
local RACE_COUNT = 3000
local FIRST_ZONE_END = ZoneConfig.getZoneStart(2)
local firstCar = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]

-- Errore casuale di un giocatore, a campana.
local function getError(errorSeconds: number): number
	local size = math.sqrt(-2 * math.log(1 - math.random()))
	return errorSeconds * size * math.cos(2 * math.pi * math.random())
end

local function playRace(car, getClickError: (gear: number) -> number, startRarity: number?)
	local startResult = { rarity = startRarity or 2, hasStarted = true, isBurned = false }
	if not startRarity then
		local holdSeconds = RaceConfig.IDEAL_HOLD_SECONDS + getClickError(0)
		startResult = RaceMath.judgeStart(math.min(holdSeconds, 1.59), math.random())
	end
	local racer = RaceRules.newRacer(car, GREEN_AT)
	local run = RaceMath.newRun(car, startResult)
	racer.run = run
	for gear in car.gearSeconds do
		local idealSeconds = RaceMath.getGearSeconds(run)
			- RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
		local clickSeconds = idealSeconds + math.clamp(getClickError(gear), -1, 0.8)
		local randomValue = if startRarity then 0 else math.random()
		RaceMath.shift(run, run.gearStartSeconds + clickSeconds, randomValue)
	end
	return run, RaceRules.decideLuck(racer, math.random(), math.random())
end

return {
	["con la prima auto si arriva alla seconda zona solo con un evento, e di rado"] = function()
		math.randomseed(11)
		for errorSeconds, maxShare in { [0.04] = 0.1, [0.08] = 0.04, [0.16] = 0.02 } do
			local exitCount = 0
			for _ = 1, RACE_COUNT do
				local _, luckResult = playRace(firstCar, function()
					return getError(errorSeconds)
				end)
				if luckResult.distance >= FIRST_ZONE_END then
					exitCount += 1
					assert(luckResult.eventId ~= "NoEvent", `{luckResult.distance} m senza evento`)
				end
			end
			assert(exitCount > 0, "nemmeno un evento basta")
			assert(exitCount / RACE_COUNT < maxShare, `{errorSeconds} s: {exitCount} corse`)
		end
	end,

	["con le auto Leggendarie basta azzeccare un cambio per uscire dalla prima zona"] = function()
		for _, car in CarConfig.CAR_LIST do
			if car.tier < 4 then
				continue
			end
			local _, missed = playRace(car, function()
				return 0.5
			end, 2)
			assert(missed.distance < FIRST_ZONE_END, `{car.id}: esce sbagliando tutto`)
			for hitGear in car.gearSeconds do
				local run, luckResult = playRace(car, function(gear)
					return if gear == hitGear then 0 else 0.5
				end, 2)
				assert(run.hitCount == 1)
				assert(luckResult.distance >= FIRST_ZONE_END, `{car.id}: {luckResult.distance} m`)
			end
		end
	end,

	["ogni auto esce dalla prima zona più spesso della precedente"] = function()
		local previousCount = -1
		for _, car in CarConfig.CAR_LIST do
			math.randomseed(12)
			local exitCount = 0
			for _ = 1, RACE_COUNT do
				local _, luckResult = playRace(car, function()
					return getError(0.08)
				end)
				exitCount += if luckResult.distance >= FIRST_ZONE_END then 1 else 0
			end
			assert(exitCount > previousCount or exitCount == RACE_COUNT, car.id)
			previousCount = exitCount
		end
	end,
}

-- Controlla i potenziamenti: valori, prezzi e confronto con l'auto successiva.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")
local UpgradeConfig = require("../src/ReplicatedStorage/Shared/UpgradeConfig")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local CARS = CarConfig.CAR_LIST
local MAX_LEVEL = UpgradeConfig.MAX_LEVEL
local MAXED = { BaseSpeed = MAX_LEVEL, StartSpeed = MAX_LEVEL, ShiftSpeed = MAX_LEVEL }

-- Corsa intera con lo stesso errore a ogni cambio e senza fortuna.
local function runRace(car, startRarity: number, errorSeconds: number)
	local run = RaceMath.newRun(car, { rarity = startRarity, hasStarted = true, isBurned = false })
	for _ in car.gearSeconds do
		local idealSeconds = RaceMath.getGearSeconds(run)
			- RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
		assert(RaceMath.shift(run, run.gearStartSeconds + idealSeconds + errorSeconds, 0))
	end
	RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
	return run
end

return {
	["tre statistiche, quattro livelli, ognuna con un nome"] = function()
		assert(#UpgradeConfig.STAT_IDS == 3 and MAX_LEVEL == 4)
		for _, statId in UpgradeConfig.STAT_IDS do
			assert(Texts.STAT_NAMES[statId], statId)
			assert(UpgradeConfig.isStat(statId))
		end
		assert(not UpgradeConfig.isStat("Boh"))
	end,

	["senza potenziamenti l'auto è quella di CarConfig"] = function()
		for _, car in CARS do
			local sameCar = UpgradeConfig.getUpgradedCar(car, {})
			assert(sameCar.potential == car.potential and sameCar.id == car.id)
			assert(sameCar.baseSpeedKmh == car.baseSpeedKmh)
		end
	end,

	["ogni livello alza la sua statistica e i metri, e costa di più"] = function()
		for _, car in CARS do
			for _, statId in UpgradeConfig.STAT_IDS do
				local previousPrice = 0
				for level = 1, MAX_LEVEL do
					local name = `{car.id}, {statId} {level}`
					local value = UpgradeConfig.getStat(car, statId, level)
					assert(value > UpgradeConfig.getStat(car, statId, level - 1), name)
					local price = UpgradeConfig.getPrice(car, level)
					assert(price > previousPrice and price % 1 == 0, name)
					previousPrice = price
					local before = UpgradeConfig.getUpgradedCar(car, { [statId] = level - 1 })
					local after = UpgradeConfig.getUpgradedCar(car, { [statId] = level })
					assert(after.potential > before.potential, name)
				end
			end
		end
	end,

	["al massimo un'auto supera di poco quella dopo appena comprata, a parità di click"] = function()
		for index = 1, #CARS - 1 do
			local maxedCar = UpgradeConfig.getUpgradedCar(CARS[index], MAXED)
			local nextCar = CARS[index + 1]
			for _, startRarity in { 2, 500, 200000 } do
				for _, errorSeconds in { 0, 0.03, 0.06, 0.12, 0.4 } do
					local maxedDistance = runRace(maxedCar, startRarity, errorSeconds).distance
					local nextDistance = runRace(nextCar, startRarity, errorSeconds).distance
					local ratio = maxedDistance / nextDistance
					assert(ratio > 1.02 and ratio < 1.1, `{maxedCar.id}, {errorSeconds}: {ratio}`)
				end
			end
		end
	end,

	["ogni livello comprato aggiunge un dettaglio, in ogni combinazione"] = function()
		assert(#UpgradeConfig.getDetailNames({}) == 0)
		for baseLevel = 0, MAX_LEVEL do
			for startLevel = 0, MAX_LEVEL do
				for shiftLevel = 0, MAX_LEVEL do
					local names = UpgradeConfig.getDetailNames({
						BaseSpeed = baseLevel,
						StartSpeed = startLevel,
						ShiftSpeed = shiftLevel,
					})
					assert(#names == baseLevel + startLevel + shiftLevel)
					assert(shiftLevel == 0 or table.find(names, `ShiftSpeed{shiftLevel}`))
				end
			end
		end
	end,

	["potenziare tutto costa meno dell'auto successiva"] = function()
		for index = 1, #CARS - 1 do
			local total = 0
			for level = 1, MAX_LEVEL do
				total += UpgradeConfig.getPrice(CARS[index], level) * #UpgradeConfig.STAT_IDS
			end
			local share = total / CARS[index + 1].price
			assert(share > 0.5 and share < 0.7, `{CARS[index].id}: {share}`)
		end
	end,

	["partenza e cambi potenziati si sentono subito, ma non sballano i metri finali"] = function()
		for _, car in CARS do
			local maxedCar = UpgradeConfig.getUpgradedCar(car, MAXED)
			local start = { rarity = 2000, hasStarted = true, isBurned = false }
			local speed = RaceMath.newRun(car, start).speed
			assert(speed > 0 and RaceMath.newRun(maxedCar, start).speed > speed, car.id)
			for _, startRarity in { 2, 2000, 200000 } do
				for _, errorSeconds in { 0, 0.05, 0.1, 0.4 } do
					local run = runRace(maxedCar, startRarity, errorSeconds)
					local expected = RaceMath.getRarityDistance(maxedCar, run.rarity)
					-- Se la rarità crolla dopo tanta strada l'auto non torna indietro (vedi RaceMathTest).
					local hasOvershot = run.targetSpeed == 0 and run.distance > expected
					assert(errorSeconds > 0.1 or not hasOvershot, car.id)
					assert(
						hasOvershot or math.abs(run.distance - expected) < 1e-6 * expected,
						`{car.id}: {run.distance}, non {expected}`
					)
					assert(expected < ZoneConfig.ROAD_LENGTH, car.id)
				end
			end
		end
	end,
}

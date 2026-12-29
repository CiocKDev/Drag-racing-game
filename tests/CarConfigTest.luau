-- Controlla le auto: ordine, prezzi e che ognuna superi la precedente a parità di click.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceRules = require("../src/ReplicatedStorage/Shared/RaceRules")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RewardConfig = require("../src/ReplicatedStorage/Shared/RewardConfig")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")

local CARS = CarConfig.CAR_LIST
local GREEN_AT = 1000
local SOLO = RewardConfig.getResultFactor("Solo", 1, 1)

-- Metri ufficiali di una corsa con lo stesso errore a ogni cambio e senza fortuna.
local function getDistance(car, startRarity: number, errorSeconds: number): number
	local racer = RaceRules.newRacer(car, GREEN_AT)
	local run = RaceMath.newRun(car, { rarity = startRarity, hasStarted = true, isBurned = false })
	racer.run = run
	for _ in car.gearSeconds do
		local idealSeconds = RaceMath.getGearSeconds(run)
			- RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
		assert(RaceMath.shift(run, run.gearStartSeconds + idealSeconds + errorSeconds, 0))
	end
	return RaceRules.decideLuck(racer, 0.5, 0.5).distance
end

-- Monete medie di chi vince un 1v1 tra due giocatori medi: simulando 5.000 gare con la prima auto e un
-- errore tipico di 0,08 s sono 656, cioè questa parte del potenziale.
local DUEL_WIN_POTENTIAL_SHARE = 0.82

local function getDuelWinCoins(car): number
	local meters = car.potential * DUEL_WIN_POTENTIAL_SHARE
	return meters * RewardConfig.COINS_PER_METER * RewardConfig.getResultFactor("Duel", 1, 2)
end

local function getSoloCoins(car, eventId: string): number
	local potential = car.potential
	return RewardConfig.getTotalCoins(
		RewardConfig.getRaceReward(car, eventId, potential, potential, SOLO)
	)
end

return {
	["ogni auto ha una scia di un colore solo suo"] = function()
		local colors = {}
		for _, car in CarConfig.CAR_LIST do
			assert(string.match(car.trailHex, "^#%x%x%x%x%x%x$"), car.id)
			assert(not colors[car.trailHex], car.id)
			colors[car.trailHex] = true
		end
	end,

	["la prima auto è gratuita e tutte hanno nome, fascia e colori"] = function()
		assert(CARS[1].id == CarConfig.DEFAULT_CAR_ID and CARS[1].price == 0)
		assert(#CARS >= 12)
		for _, car in CARS do
			assert(CarConfig.CARS[car.id] == car, `{car.id}: id doppio`)
			assert(Texts.CAR_NAMES[car.id], `manca il nome di {car.id}`)
			assert(Texts.TIER_NAMES[car.tier], `manca la fascia di {car.id}`)
			assert(car.price % 1 == 0)
			for _, colorHex in { car.colorHex, car.blocks.accentHex } do
				assert(string.match(colorHex, "^#%x%x%x%x%x%x$"), car.id)
			end
			assert(car.blocks.width < RaceConfig.LANE_WIDTH_STUDS, car.id)
		end
		assert(Texts.getCarName("Prova") == "Prova")
	end,

	["ogni auto supera la precedente a parità di click, e il salto si nota"] = function()
		for index = 2, #CARS do
			local car, previousCar = CARS[index], CARS[index - 1]
			assert(car.potential >= previousCar.potential * 1.2, car.id)
			assert(car.tier >= previousCar.tier, car.id)
			for _, startRarity in { 2, 500, 200000 } do
				for _, errorSeconds in { 0, 0.03, 0.06, 0.12, 0.2, 0.4 } do
					local distance = getDistance(car, startRarity, errorSeconds)
					local previousDistance = getDistance(previousCar, startRarity, errorSeconds)
					assert(
						distance > previousDistance * 1.1,
						`{car.id}, errore {errorSeconds}: {distance} dopo {previousDistance}`
					)
				end
			end
		end
	end,

	["ogni auto ha una velocità base più alta, tenuta anche sbagliando tutto"] = function()
		for index, car in CARS do
			local baseDistance = RaceMath.getBaseDistance(car)
			assert(math.abs(getDistance(car, 2, 0.4) - baseDistance) < 1, car.id)
			assert(baseDistance < car.potential / 2, `{car.id}: cliccare bene conta troppo poco`)
			if index > 1 then
				assert(car.baseSpeedKmh > CARS[index - 1].baseSpeedKmh, car.id)
			end
		end
	end,

	["la seconda auto costa 7 o 8 vittorie 1v1, poi l'attesa cresce"] = function()
		local previousWins = 0
		for index = 2, #CARS do
			local car, previousCar = CARS[index], CARS[index - 1]
			local wins = car.price / getDuelWinCoins(previousCar)
			assert(wins > previousWins, `{car.id}: {wins} vittorie`)
			assert(index > 2 or (wins >= 7 and wins <= 8), `{car.id}: {wins} vittorie`)
			assert(car.tier < 4 or wins > 140, `{car.id}: solo {wins} vittorie`)
			previousWins = wins
		end
	end,

	["ogni auto leggendaria, e solo quelle, ha un evento proprio"] = function()
		for _, car in CARS do
			assert((LuckConfig.OWN_EVENTS[car.id] ~= nil) == (car.tier == 4), car.id)
		end
		for carId in LuckConfig.OWN_EVENTS do
			assert(CarConfig.CARS[carId], `{carId} non esiste`)
		end
	end,

	["un colpo di fortuna con la prima auto non compra le auto migliori"] = function()
		local coins = getSoloCoins(CARS[1], LuckConfig.WORLD_END.id)
		for _, car in CARS do
			assert(car.tier <= 2 or car.price > coins * 4, car.id)
		end
		assert(CARS[#CARS].price > coins * 40)
	end,
}

-- Controlla le monete di una corsa e che un colpo di fortuna non rovini la progressione.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RewardConfig = require("../src/ReplicatedStorage/Shared/RewardConfig")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local firstCar = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]

local function getTotal(car, eventId: string, normalDistance: number, distance: number): number
	local reward = RewardConfig.getRaceReward(car, eventId, normalDistance, distance)
	return reward.distanceCoins + reward.eventCoins
end

-- Monete di un evento con la rarità data.
local function getEventTotal(car, event, rarity: number): number
	local normalDistance = car.potential * RaceMath.getSpeedFactor(rarity)
	local distance = RaceMath.getEventDistance(event, car, rarity, normalDistance, 0.5)
	return getTotal(car, event.id, normalDistance, distance)
end

return {
	["una corsa normale paga i metri, in monete intere"] = function()
		for _, eventId in { "NoEvent", "Tailwind", "SuperTurbo" } do
			local reward = RewardConfig.getRaceReward(firstCar, eventId, 400, 523.4)
			assert(reward.distanceCoins == math.round(523.4 * RewardConfig.COINS_PER_METER))
			assert(reward.eventCoins == 0)
		end
	end,

	["un evento raro non paga i metri in più"] = function()
		for eventId in RewardConfig.RARE_EVENT_POTENTIALS do
			assert(LuckConfig.getEvent(eventId), `{eventId} non esiste in LuckConfig`)
			local near = getTotal(firstCar, eventId, 400, 1000)
			assert(near == getTotal(firstCar, eventId, 400, 17000))
			assert(near % 1 == 0)
		end
	end,

	["ogni evento da Mega Nitro in su è raro"] = function()
		local megaNitro = LuckConfig.getEvent("MegaNitro")
		for _, event in LuckConfig.EVENTS do
			local isRare = RewardConfig.RARE_EVENT_POTENTIALS[event.id] ~= nil
			assert(isRare == (event.minRarity >= megaNitro.minRarity), event.id)
		end
		assert(RewardConfig.RARE_EVENT_POTENTIALS[LuckConfig.WORLD_END.id])
	end,

	["un evento più raro paga sempre di più"] = function()
		local previousBest = 0
		for index, event in LuckConfig.EVENTS do
			local nextEvent = LuckConfig.EVENTS[index + 1] or LuckConfig.WORLD_END
			local worst = getEventTotal(firstCar, event, event.minRarity)
			assert(worst > previousBest, event.id)
			previousBest = getEventTotal(firstCar, event, nextEvent.minRarity - 1)
		end
		-- La scintilla può scattare anche partendo da una rarità bassa.
		assert(getEventTotal(firstCar, LuckConfig.WORLD_END, 2) > previousBest)
	end,

	["FINE DEL MONDO con la prima auto vale poche buone corse, non tutta la strada"] = function()
		local rarity = LuckConfig.WORLD_END.minRarity
		local coins = getEventTotal(firstCar, LuckConfig.WORLD_END, rarity)
		local goodRace = getTotal(firstCar, "NoEvent", firstCar.potential, firstCar.potential)
		assert(coins <= goodRace * 15, `vale {coins / goodRace} buone corse`)
		assert(coins < ZoneConfig.ROAD_LENGTH * RewardConfig.COINS_PER_METER / 2)
	end,

	["lo stesso evento rende di più con un'auto migliore"] = function()
		local betterCar = table.clone(firstCar)
		betterCar.potential *= 2
		for eventId in RewardConfig.RARE_EVENT_POTENTIALS do
			assert(
				getTotal(betterCar, eventId, 400, 17000) > getTotal(firstCar, eventId, 400, 17000)
			)
		end
	end,
}

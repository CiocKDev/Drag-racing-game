-- Controlla le monete di una corsa e che un colpo di fortuna non rovini la progressione.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RewardConfig = require("../src/ReplicatedStorage/Shared/RewardConfig")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local firstCar = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]

local function getTotal(car, eventId: string, normalDistance: number, distance: number): number
	local reward = RewardConfig.getRaceReward(car, eventId, normalDistance, distance, 1)
	return reward.distanceCoins + reward.eventCoins
end

-- Monete di un evento con la rarità data.
local function getEventTotal(car, event, rarity: number): number
	local normalDistance = RaceMath.getRarityDistance(car, rarity)
	local distance = RaceMath.getEventDistance(event, car, rarity, normalDistance, 0.5)
	return getTotal(car, event.id, normalDistance, distance)
end

return {
	["una corsa normale paga i metri, in monete intere"] = function()
		for _, eventId in { "NoEvent", "Tailwind", "SuperTurbo" } do
			local reward = RewardConfig.getRaceReward(firstCar, eventId, 400, 523.4, 1)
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
		for _, event in LuckConfig.EVENTS do
			local isRare = RewardConfig.RARE_EVENT_POTENTIALS[event.id] ~= nil
			assert(isRare == LuckConfig.isRareEvent(event.id), event.id)
		end
		assert(RewardConfig.RARE_EVENT_POTENTIALS[LuckConfig.WORLD_END.id])
		assert(LuckConfig.isRareEvent(LuckConfig.WORLD_END.id))
		assert(LuckConfig.isRareEvent("MegaNitro") and not LuckConfig.isRareEvent("SuperTurbo"))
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

	["l'evento proprio rende più di Mega Nitro e meno di Razzo Impazzito"] = function()
		local potentials = RewardConfig.RARE_EVENT_POTENTIALS
		for _, event in LuckConfig.OWN_EVENTS do
			assert(LuckConfig.isRareEvent(event.id))
			assert(potentials[event.id] > potentials.MegaNitro, event.id)
			assert(potentials[event.id] < potentials.CrazyRocket, event.id)
		end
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

	["il Solo paga molto meno di qualsiasi risultato premiato contro altri"] = function()
		local solo = RewardConfig.getResultFactor("Solo", 1, 1)
		assert(solo > 0 and solo * 2 < RewardConfig.LAST_PAID_PLACE_FACTOR)
		assert(solo * 6 < RewardConfig.getResultFactor("Duel", 1, 2))
		local reward = RewardConfig.getRaceReward(firstCar, "MegaNitro", 400, 1500, solo)
		assert(reward.distanceCoins == math.round(400 * solo))
		assert(reward.eventCoins == math.round(firstCar.potential * solo))
	end,

	["il nuovo record in Solo rende più del Solo e meno di ogni premio contro altri"] = function()
		local solo = RewardConfig.getResultFactor("Solo", 1, 1)
		local reward = RewardConfig.getRaceReward(firstCar, "NoEvent", 800, 800, solo)
		reward.recordCoins = RewardConfig.getRecordCoins(800)
		assert(reward.recordCoins > 0 and reward.recordCoins % 1 == 0)
		local total = RewardConfig.getTotalCoins(reward)
		assert(total == reward.distanceCoins + reward.recordCoins)
		assert(total < 800 * RewardConfig.COINS_PER_METER * RewardConfig.LAST_PAID_PLACE_FACTOR)
	end,

	["chi perde l'1v1 non prende nulla, nemmeno con un evento raro"] = function()
		local factor = RewardConfig.getResultFactor("Duel", 2, 2)
		local reward = RewardConfig.getRaceReward(firstCar, "MegaNitro", 400, 1500, factor)
		assert(reward.distanceCoins == 0 and reward.eventCoins == 0)
	end,

	["il pareggio rende più del record in Solo e meno di ogni premio nel Multiplayer"] = function()
		local draw = RewardConfig.getResultFactor("Duel", 1, 2, true)
		assert(draw > RewardConfig.SOLO_RECORD_FACTOR)
		assert(draw < RewardConfig.LAST_PAID_PLACE_FACTOR)
	end,

	["nel Multiplayer paga solo la prima metà (3 su 5), e sempre di più verso il primo posto"] = function()
		assert(RewardConfig.getPaidPlaces(5) == 3)
		local duelWin = RewardConfig.getResultFactor("Duel", 1, 2)
		for racerCount = 2, 8 do
			assert(RewardConfig.getResultFactor("Multiplayer", 1, racerCount) > duelWin)
			for place = 1, racerCount do
				local factor = RewardConfig.getResultFactor("Multiplayer", place, racerCount)
				local isPaid = place <= math.ceil(racerCount / 2)
				assert((factor > 0) == isPaid, `{place} su {racerCount}: {factor}`)
				if place > 1 and isPaid then
					assert(
						factor < RewardConfig.getResultFactor("Multiplayer", place - 1, racerCount)
					)
				end
			end
		end
	end,
	["in una gara tra amici il premio cala a ogni vittoria contro la stessa compagnia"] = function()
		local previous = RewardConfig.getFriendWinFactor(0)
		assert(previous < RewardConfig.DUEL_WIN_FACTOR, "meno di una vittoria in coda")
		assert(previous > RewardConfig.SOLO_FACTOR, "più del Solo")
		for wins = 1, 9 do
			local factor = RewardConfig.getFriendWinFactor(wins)
			assert(factor < previous, `vittoria {wins + 1} deve rendere meno della {wins}`)
			assert(
				factor > RewardConfig.SOLO_FACTOR,
				`vittoria {wins + 1} deve restare sopra il Solo`
			)
			previous = factor
		end
	end,

	["in una gara tra amici paga solo chi vince, una volta sola"] = function()
		assert(
			RewardConfig.getPrivateResultFactor(1, false, 0) == RewardConfig.getFriendWinFactor(0),
			"vittoria"
		)
		assert(RewardConfig.getPrivateResultFactor(2, false, 0) == 0, "secondo posto niente")
		assert(RewardConfig.getPrivateResultFactor(1, true, 0) == 0, "pareggio niente")
	end,
}

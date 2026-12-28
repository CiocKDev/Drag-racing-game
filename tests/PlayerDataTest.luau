-- Controlla i due record: normale e fortunato.

local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")

local NO_COINS = { distanceCoins = 0, eventCoins = 0, recordCoins = 0 }

return {
	["al primo ingresso non c'è un record"] = function()
		local data = PlayerData.new()
		assert(data.bestDistance == 0 and data.bestLuckyDistance == 0)
		assert(PlayerData.getNewRecord(data, "NoEvent", 0) == nil)
		assert(PlayerData.getNewRecord(data, "NoEvent", 0.5) == "Normal")
	end,

	["ogni evento aggiorna solo il suo record"] = function()
		local events = table.clone(LuckConfig.EVENTS)
		table.insert(events, LuckConfig.WORLD_END)
		for _, event in events do
			local data = PlayerData.new()
			data.bestDistance, data.bestLuckyDistance = 300, 300
			PlayerData.addRace(data, NO_COINS, event.id, 5000)
			local isRare = LuckConfig.isRareEvent(event.id)
			assert(data.bestDistance == (if isRare then 300 else 5000), event.id)
			assert(data.bestLuckyDistance == (if isRare then 5000 else 300), event.id)
		end
	end,

	["il record non scende e va superato, non pareggiato"] = function()
		local data = PlayerData.new()
		PlayerData.addRace(data, NO_COINS, "NoEvent", 500)
		assert(PlayerData.getNewRecord(data, "Tailwind", 500) == nil)
		assert(PlayerData.getNewRecord(data, "Tailwind", 500.1) == "Normal")
		-- Il record normale non conta per quello fortunato.
		assert(PlayerData.getNewRecord(data, "MegaNitro", 400) == "Lucky")
		PlayerData.addRace(data, NO_COINS, "NoEvent", 200)
		assert(data.bestDistance == 500 and data.races == 2)
	end,
}

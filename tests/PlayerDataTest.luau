-- Controlla i due record: normale e fortunato.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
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

	["comprare paga il prezzo una volta sola e sceglie l'auto"] = function()
		local data = PlayerData.new()
		local car = CarConfig.CAR_LIST[2]
		data.coins = car.price * 2 + 5
		assert(PlayerData.buyCar(data, car.id) == "Done")
		assert(PlayerData.buyCar(data, car.id) == "AlreadyOwned")
		assert(data.coins == car.price + 5 and #data.ownedCars == 2)
		assert(data.selectedCar == car.id and PlayerData.getSelectedCar(data) == car)
	end,

	["non si compra senza monete o un'auto che non esiste"] = function()
		local data = PlayerData.new()
		local car = CarConfig.CAR_LIST[2]
		data.coins = car.price - 1
		assert(PlayerData.buyCar(data, car.id) == "NotEnoughCoins")
		assert(PlayerData.buyCar(data, "Boh") == "Unavailable")
		assert(PlayerData.buyCar(data, CarConfig.DEFAULT_CAR_ID) == "AlreadyOwned")
		assert(data.coins == car.price - 1 and #data.ownedCars == 1)
		data.coins += 1
		assert(PlayerData.buyCar(data, car.id) == "Done" and data.coins == 0)
	end,

	["si sceglie solo un'auto che si possiede"] = function()
		local data = PlayerData.new()
		local car = CarConfig.CAR_LIST[2]
		assert(PlayerData.selectCar(data, car.id) == "NotOwned")
		assert(PlayerData.selectCar(data, "Boh") == "Unavailable")
		assert(data.selectedCar == CarConfig.DEFAULT_CAR_ID)
		table.insert(data.ownedCars, car.id)
		assert(PlayerData.selectCar(data, car.id) == "Done" and data.selectedCar == car.id)
	end,

	["se l'auto salvata non esiste più si corre con la prima"] = function()
		local data = PlayerData.new()
		data.selectedCar = "Boh"
		assert(PlayerData.getSelectedCar(data).id == CarConfig.DEFAULT_CAR_ID)
	end,
}

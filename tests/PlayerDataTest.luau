-- Controlla i due record: normale e fortunato.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")

local UpgradeConfig = require("../src/ReplicatedStorage/Shared/UpgradeConfig")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local NO_COINS = { distanceCoins = 0, eventCoins = 0, recordCoins = 0, zoneCoins = 0 }

return {
	["è arrivato in fondo chi si è fermato nell'ultima zona, anche grazie a un evento"] = function()
		local lastStart = ZoneConfig.getZoneStart(#ZoneConfig.ZONES)
		for _, field in { "bestDistance", "bestLuckyDistance" } do
			local data = PlayerData.new()
			assert(not PlayerData.hasReachedEnd(data))
			data[field] = lastStart - 0.1
			assert(not PlayerData.hasReachedEnd(data), field)
			data[field] = lastStart
			assert(PlayerData.hasReachedEnd(data), field)
		end
	end,

	["la serie conta vittorie o sconfitte di fila, e la bravura segue le corse senza eventi rari"] = function()
		local data = PlayerData.new()
		local car = PlayerData.getSelectedCar(data)
		local function race(distance, isGoodResult, eventId)
			local luckResult =
				{ eventId = eventId or "NoEvent", rarity = 2, distance = distance * car.potential }
			PlayerData.addForm(data, car, luckResult, isGoodResult)
		end
		race(0.4, nil)
		assert(data.rankedRaces == 0 and data.rankedStreak == 0)
		assert(math.abs(data.averageShare - 0.4) < 1e-9)
		race(0.4, true)
		race(0.4, true)
		assert(data.rankedStreak == 2)
		race(0.4, false)
		assert(data.rankedStreak == -1, "Una sconfitta deve far ripartire la serie")
		race(0.4, nil)
		assert(data.rankedStreak == -1 and data.rankedRaces == 3)
		race(20, true, "WorldEnd")
		assert(math.abs(data.averageShare - 0.4) < 1e-9, "La fortuna non è bravura")
		race(1, true)
		assert(data.averageShare > 0.4 and data.averageShare < 1)
	end,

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

	["un potenziamento si paga, sale di un livello alla volta e si ferma al massimo"] = function()
		local data = PlayerData.new()
		local car = CarConfig.CAR_LIST[1]
		local prices = 0
		for level = 1, UpgradeConfig.MAX_LEVEL do
			prices += UpgradeConfig.getPrice(car, level)
		end
		data.coins = prices + 7
		for level = 1, UpgradeConfig.MAX_LEVEL do
			assert(PlayerData.buyUpgrade(data, car.id, "StartSpeed") == "Done")
			local upgrades = PlayerData.getUpgrades(data, car.id)
			assert(UpgradeConfig.getLevel(upgrades, "StartSpeed") == level)
			assert(UpgradeConfig.getLevel(upgrades, "BaseSpeed") == 0)
		end
		assert(data.coins == 7)
		assert(PlayerData.buyUpgrade(data, car.id, "StartSpeed") == "MaxLevel" and data.coins == 7)
		assert(next(PlayerData.getUpgrades(data, "Bubble")) == nil)
	end,

	["non si potenzia senza monete, un'auto non propria o una statistica inventata"] = function()
		local data = PlayerData.new()
		local car = CarConfig.CAR_LIST[1]
		data.coins = UpgradeConfig.getPrice(car, 1) - 1
		assert(PlayerData.buyUpgrade(data, car.id, "BaseSpeed") == "NotEnoughCoins")
		data.coins = 1000000
		assert(PlayerData.buyUpgrade(data, car.id, "Boh") == "Unavailable")
		assert(PlayerData.buyUpgrade(data, "Boh", "BaseSpeed") == "Unavailable")
		assert(PlayerData.buyUpgrade(data, "Bubble", "BaseSpeed") == "NotOwned")
		assert(data.coins == 1000000 and next(data.upgrades) == nil)
	end,

	["si sceglie solo una vernice sbloccata, e si può tornare al colore originale"] = function()
		local data = PlayerData.new()
		assert(PlayerData.selectPaint(data, "PolarFrost") == "PaintLocked")
		assert(PlayerData.selectPaint(data, "Boh") == "Unavailable")
		assert(data.selectedPaint == "" and PlayerData.getSelectedPaint(data) == "")
		table.insert(data.paints, "PolarFrost")
		assert(PlayerData.selectPaint(data, "PolarFrost") == "Done")
		assert(PlayerData.getSelectedPaint(data) == "PolarFrost")
		assert(PlayerData.selectPaint(data, "") == "Done")
		assert(PlayerData.getSelectedPaint(data) == "")
	end,

	["una vernice salvata che non esiste più o non è sbloccata diventa il colore originale"] = function()
		local data = PlayerData.new()
		data.selectedPaint = "PolarFrost"
		assert(PlayerData.getSelectedPaint(data) == "")
		data.selectedPaint, data.paints = "Boh", { "Boh" }
		assert(PlayerData.getSelectedPaint(data) == "")
	end,

	["se l'auto salvata non esiste più si corre con la prima"] = function()
		local data = PlayerData.new()
		data.selectedCar = "Boh"
		assert(PlayerData.getSelectedCar(data).id == CarConfig.DEFAULT_CAR_ID)
	end,
}

-- Controlla i container: percentuali, prezzi, doppioni e che il server faccia pagare una volta sola.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local ContainerConfig = require("../src/ReplicatedStorage/Shared/ContainerConfig")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")

local CONTAINERS = ContainerConfig.CONTAINER_LIST
local STREET = ContainerConfig.CONTAINERS.Street

-- ContainerService vero, con dati, orologio e numero casuale finti.
local function newServer()
	local server = { now = 100, roll = 0, hasData = true, canSend = true }
	local remotes = { OpenContainer = {} }
	local leave
	local services = {
		Players = {
			PlayerRemoving = {
				Connect = function(_, listener)
					leave = listener
				end,
			},
		},
		ReplicatedStorage = {
			Remotes = remotes,
			Shared = { ContainerConfig = ContainerConfig, PlayerData = PlayerData, Types = {} },
		},
	}
	local modules = {
		DataService = {
			changeData = function(player, change)
				return if server.hasData then change(player.data) else nil
			end,
		},
		MessageLimiter = {
			canSend = function()
				return server.canSend
			end,
		},
	}
	local environment = {
		game = {
			GetService = function(_, name)
				return services[name]
			end,
		},
		script = { Parent = modules },
		os = {
			clock = function()
				return server.now
			end,
		},
		Random = {
			new = function()
				return {
					NextNumber = function()
						return server.roll
					end,
				}
			end,
		},
		-- I moduli finti sono già tabelle.
		require = function(module)
			return module
		end,
	}
	local source = fs.readFile("src/ServerScriptService/Services/ContainerService.luau")
	luau.load(source, { debugName = "ContainerService", environment = environment })().init()
	function server.join(coins: number)
		local player = { data = PlayerData.new() }
		player.data.coins = coins
		return player
	end
	function server.open(player, containerId)
		return remotes.OpenContainer.OnServerInvoke(player, containerId)
	end
	function server.leave(player)
		leave(player)
	end
	return server
end

return {
	["le percentuali sono positive e sommano a 100, con auto vere e mai ripetute"] = function()
		for _, container in CONTAINERS do
			local total, seen = 0, {}
			for _, item in container.items do
				assert(CarConfig.CARS[item.carId], `{container.id}: {item.carId} non esiste`)
				assert(CarConfig.CARS[item.carId].price > 0, `{item.carId} è gratuita`)
				assert(not seen[item.carId], `{container.id}: {item.carId} ripetuta`)
				assert(item.percent > 0, item.carId)
				seen[item.carId] = true
				total += item.percent
			end
			assert(math.abs(total - 100) < 1e-9, `{container.id}: {total}%`)
		end
	end,

	["l'estrazione segue le percentuali mostrate"] = function()
		local steps = 10000
		for _, container in CONTAINERS do
			local counts = {}
			for step = 0, steps - 1 do
				local carId = ContainerConfig.pickCarId(container, (step + 0.5) / steps)
				counts[carId] = (counts[carId] or 0) + 1
			end
			for _, item in container.items do
				local percent = (counts[item.carId] or 0) * 100 / steps
				assert(math.abs(percent - item.percent) < 0.02, `{item.carId}: {percent}%`)
			end
			local last = container.items[#container.items].carId
			assert(ContainerConfig.pickCarId(container, 1) == last)
		end
	end,

	["un'auto precisa costa in media più che nel garage"] = function()
		for _, container in CONTAINERS do
			for _, wanted in container.items do
				-- Il caso più conveniente: tutte le altre sono già doppioni e ridanno monete.
				local cost = container.price
				for _, item in container.items do
					if item ~= wanted then
						cost -= ContainerConfig.getDuplicateCoins(item.carId) * item.percent / 100
					end
				end
				local averageCost = cost / (wanted.percent / 100)
				assert(
					averageCost > CarConfig.CARS[wanted.carId].price,
					`{container.id}: {wanted.carId} costa in media {averageCost}`
				)
			end
		end
	end,

	["nessun doppione rende quanto il container"] = function()
		for _, container in CONTAINERS do
			for _, item in container.items do
				local coins = ContainerConfig.getDuplicateCoins(item.carId)
				assert(
					coins > 0 and coins < container.price,
					`{container.id}: {item.carId} {coins}`
				)
			end
		end
	end,

	["ogni container ha un nome e un id solo suo"] = function()
		local seen = {}
		for _, container in CONTAINERS do
			assert(Texts.CONTAINER_NAMES[container.id], container.id)
			assert(not seen[container.id], container.id)
			seen[container.id] = true
		end
	end,

	["un'auto nuova si paga e resta, senza cambiare quella in uso"] = function()
		local server = newServer()
		local player = server.join(STREET.price + 5)
		local answer = server.open(player, "Street")
		assert(answer.result == "Done" and answer.carId == "Bubble")
		assert(answer.duplicateCoins == 0)
		assert(player.data.coins == 5)
		assert(PlayerData.ownsCar(player.data, "Bubble"))
		assert(player.data.selectedCar == CarConfig.DEFAULT_CAR_ID)
	end,

	["un doppione diventa monete e non si aggiunge due volte"] = function()
		local server = newServer()
		local player = server.join(STREET.price)
		table.insert(player.data.ownedCars, "Bubble")
		local answer = server.open(player, "Street")
		local coins = ContainerConfig.getDuplicateCoins("Bubble")
		assert(answer.result == "Done" and answer.duplicateCoins == coins)
		assert(player.data.coins == coins)
		assert(#player.data.ownedCars == 2)
	end,

	["due richieste rapide pagano e aprono una volta sola"] = function()
		local server = newServer()
		local player = server.join(STREET.price * 3)
		assert(server.open(player, "Street").result == "Done")
		server.now += 0.1
		server.roll = 0.5
		assert(server.open(player, "Street").result == "Unavailable")
		assert(player.data.coins == STREET.price * 2)
		assert(#player.data.ownedCars == 2)
		-- Chi tiene premuto di nuovo può aprirne un altro, e un altro giocatore non aspetta nessuno.
		assert(server.open(server.join(STREET.price), "Street").result == "Done")
		server.now += ContainerConfig.HOLD_SECONDS
		assert(server.open(player, "Street").result == "Done")
		assert(player.data.coins == STREET.price)
		server.leave(player)
		assert(server.open(player, "Street").result == "Done", "uscendo l'attesa si dimentica")
	end,

	["richieste non valide non cambiano nulla"] = function()
		local server = newServer()
		local player = server.join(STREET.price - 1)
		assert(server.open(player, "Street").result == "NotEnoughCoins")
		player.data.coins = STREET.price
		for _, containerId in { "Nope", 3, {}, 0 / 0, true } :: { any } do
			assert(server.open(player, containerId).result == "Unavailable")
		end
		assert(server.open(player, nil).result == "Unavailable")
		server.canSend = false
		assert(server.open(player, "Street").result == "Unavailable")
		server.canSend, server.hasData = true, false
		assert(server.open(player, "Street").result == "Unavailable")
		assert(player.data.coins == STREET.price and #player.data.ownedCars == 1)
	end,
}

-- Prova i salvataggi: DataService e il vero ProfileStore girano in server finti, che condividono un
-- DataStore finto da guastare a comando. Il tempo dei server scorre TIME_SCALE volte più veloce.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")

local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local TIME_SCALE = 300
local USER_ID = 7
local KEY = `Player_{USER_ID}`

local PROFILE_STORE = fs.readFile("src/ServerScriptService/Vendor/ProfileStore.luau")
local DATA_SERVICE = fs.readFile("src/ServerScriptService/Services/DataService.luau")

local lastJobId = 0

local function copy(value)
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, child in value do
		result[key] = copy(child)
	end
	return result
end

local function newSignal()
	local listeners = {}
	return {
		Connect = function(_, listener)
			listeners[listener] = true
			return {
				Disconnect = function()
					listeners[listener] = nil
				end,
			}
		end,
		fire = function(...)
			for listener in table.clone(listeners) do
				task.spawn(listener, ...)
			end
		end,
	}
end

-- Ciò che i server hanno in comune: i dati salvati e i messaggi tra server.
local function newCloud()
	local cloud = { saved = {}, isBroken = false, topics = {} }
	cloud.dataStore = {
		UpdateAsync = function(_, key, transform)
			task.wait()
			if cloud.isBroken then
				error("502: API Services rejected request")
			end
			local value = transform(copy(cloud.saved[key]))
			cloud.saved[key] = copy(value)
			return copy(value), {}
		end,
	}
	return cloud
end

local function newServer(cloud)
	lastJobId += 1
	local server = { warnings = {}, updates = {}, isClosed = false }
	local heartbeat = newSignal()
	local closeCallbacks = {}
	local currentPlayers = {}

	local players = {
		PlayerAdded = newSignal(),
		PlayerRemoving = newSignal(),
		GetPlayers = function()
			return {}
		end,
	}
	local services = {
		Players = players,
		DataStoreService = {
			GetDataStore = function()
				return cloud.dataStore
			end,
		},
		MessagingService = {
			SubscribeAsync = function(_, topic, listener)
				cloud.topics[topic] = cloud.topics[topic] or newSignal()
				return cloud.topics[topic]:Connect(listener)
			end,
			PublishAsync = function(_, topic, data)
				if cloud.topics[topic] then
					cloud.topics[topic].fire({ Data = data })
				end
			end,
		},
		HttpService = {
			GenerateGUID = function()
				return `{os.clock()}-{math.random()}`
			end,
		},
		RunService = {
			Heartbeat = heartbeat,
			IsStudio = function()
				return false
			end,
		},
		ReplicatedStorage = {
			Shared = { PlayerData = PlayerData, Texts = Texts, Types = {} },
			Remotes = {
				DataUpdate = {
					FireClient = function(_, _player, data)
						table.insert(server.updates, copy(data))
					end,
				},
			},
		},
		ServerScriptService = { Vendor = {} },
	}
	local environment = {
		game = {
			PlaceId = 1,
			JobId = `job{lastJobId}`,
			GetService = function(_, name)
				return services[name]
			end,
			BindToClose = function(_, callback)
				table.insert(closeCallbacks, callback)
			end,
		},
		script = { Name = "Test" },
		Instance = {
			new = function()
				return { SetExperimentalFeatures = function() end }
			end,
		},
		task = {
			spawn = task.spawn,
			wait = function(seconds: number?)
				return task.wait((seconds or 0) / TIME_SCALE)
			end,
		},
		os = {
			clock = function()
				return os.clock() * TIME_SCALE
			end,
			time = os.time,
		},
		warn = function(message)
			table.insert(server.warnings, tostring(message))
		end,
		-- I moduli finti sono già tabelle.
		require = function(module)
			return module
		end,
	}
	local function load(source: string, name: string)
		return luau.load(source, { debugName = name, environment = environment })()
	end
	services.ServerScriptService.Vendor.ProfileStore = load(PROFILE_STORE, "ProfileStore")
	server.dataService = load(DATA_SERVICE, "DataService")
	server.dataService.init()

	task.spawn(function()
		while not server.isClosed do
			heartbeat.fire()
			task.wait()
		end
	end)

	function server.join()
		local player = { UserId = USER_ID, Parent = players, attributes = {} }
		function player.SetAttribute(_, name, value)
			player.attributes[name] = value
		end
		function player.Kick(_, message)
			player.kickMessage = message
			server.leave(player)
		end
		currentPlayers[player] = true
		players.PlayerAdded.fire(player)
		return player
	end

	function server.leave(player)
		if currentPlayers[player] then
			currentPlayers[player] = nil
			players.PlayerRemoving.fire(player)
			player.Parent = nil
		end
	end

	-- Come la chiusura di un server vero: aspetta che i salvataggi siano finiti.
	function server.close()
		for _, callback in closeCallbacks do
			callback()
		end
		server.isClosed = true
	end

	return server
end

local function waitUntil(description: string, check: () -> any)
	local startedAt = os.clock()
	while not check() do
		assert(os.clock() - startedAt < 5, `tempo scaduto: {description}`)
		task.wait()
	end
end

local function giveCoins(server, player, coins: number): boolean
	local reward = { distanceCoins = coins, eventCoins = 0, recordCoins = 0, zoneCoins = 0 }
	return server.dataService.addRace(player, reward, "NoEvent", coins)
end

-- Un giocatore che ha già salvato queste monete, con una corsa.
local function newCloudWithCoins(coins: number)
	local cloud = newCloud()
	local server = newServer(cloud)
	local player = server.join()
	assert(server.dataService.waitForData(player))
	assert(giveCoins(server, player, coins))
	server.leave(player)
	server.close()
	assert(cloud.saved[KEY].Data.coins == coins)
	return cloud
end

return {
	["monete e corse restano dopo il riavvio"] = function()
		local cloud = newCloudWithCoins(120)
		local server = newServer(cloud)
		local player = server.join()
		assert(server.dataService.waitForData(player))
		assert(server.updates[1].coins == 120 and server.updates[1].races == 1)
		local reward = { distanceCoins = 30, eventCoins = 35, recordCoins = 10, zoneCoins = 5 }
		assert(server.dataService.addRace(player, reward, "MegaNitro", 900))
		assert(server.updates[2].coins == 200 and server.updates[2].races == 2)
		-- Si salva già all'uscita, senza aspettare la chiusura del server.
		server.leave(player)
		waitUntil("salvataggio all'uscita", function()
			return cloud.saved[KEY].MetaData.ActiveSession == nil
		end)
		assert(cloud.saved[KEY].Data.coins == 200)
		server.close()
	end,

	["il record normale resta dopo il riavvio e un evento raro non lo tocca"] = function()
		local cloud = newCloudWithCoins(120.5)
		local server = newServer(cloud)
		local player = server.join()
		assert(server.dataService.waitForData(player))
		assert(server.dataService.getData(player).bestDistance == 120.5)
		local reward = { distanceCoins = 0, eventCoins = 0, recordCoins = 0, zoneCoins = 0 }
		assert(server.dataService.addRace(player, reward, "WorldEnd", 17000))
		server.close()
		local saved = cloud.saved[KEY].Data
		assert(saved.bestDistance == 120.5 and saved.bestLuckyDistance == 17000)
	end,

	["chi arriva in fondo alla strada è segnato per tutti, subito e quando rientra"] = function()
		local cloud = newCloudWithCoins(120.5)
		local server = newServer(cloud)
		local player = server.join()
		assert(server.dataService.waitForData(player))
		assert(player.attributes.HasReachedEnd == false)
		local reward = { distanceCoins = 0, eventCoins = 0, recordCoins = 0, zoneCoins = 0 }
		assert(server.dataService.addRace(player, reward, "WorldEnd", ZoneConfig.LAST_STOP_METER))
		assert(player.attributes.HasReachedEnd == true)
		server.leave(player)
		server.close()
		local nextServer = newServer(cloud)
		local samePlayer = nextServer.join()
		assert(nextServer.dataService.waitForData(samePlayer))
		assert(samePlayer.attributes.HasReachedEnd == true, "dimenticato dopo il riavvio")
		nextServer.close()
	end,

	["la vernice sbloccata e scelta resta dopo il riavvio"] = function()
		local cloud = newCloud()
		local server = newServer(cloud)
		local player = server.join()
		assert(server.dataService.waitForData(player))
		server.dataService.changeData(player, function(data)
			table.insert(data.paints, "PolarFrost")
			return PlayerData.selectPaint(data, "PolarFrost")
		end)
		server.leave(player)
		server.close()

		local nextServer = newServer(cloud)
		assert(nextServer.dataService.waitForData(nextServer.join()))
		assert(PlayerData.getSelectedPaint(nextServer.updates[1]) == "PolarFrost")
		nextServer.close()
	end,

	["alla chiusura del server si salva anche chi è ancora dentro"] = function()
		local cloud = newCloud()
		local server = newServer(cloud)
		local player = server.join()
		assert(server.dataService.waitForData(player))
		giveCoins(server, player, 80)
		server.close()
		assert(cloud.saved[KEY].Data.coins == 80)
		assert(cloud.saved[KEY].MetaData.ActiveSession == nil)
	end,

	["si salva da solo anche mentre si gioca"] = function()
		local cloud = newCloud()
		local server = newServer(cloud)
		local player = server.join()
		assert(server.dataService.waitForData(player))
		giveCoins(server, player, 80)
		waitUntil("salvataggio periodico", function()
			return cloud.saved[KEY].Data.coins == 80
		end)
		server.close()
	end,

	["un errore di salvataggio viene registrato e non cambia le monete"] = function()
		local cloud = newCloudWithCoins(120)
		local server = newServer(cloud)
		local player = server.join()
		assert(server.dataService.waitForData(player))
		giveCoins(server, player, 30)
		cloud.isBroken = true
		server.leave(player)
		waitUntil("due errori registrati", function()
			return #server.warnings >= 2
		end)
		assert(string.find(server.warnings[1], "502"))
		assert(cloud.saved[KEY].Data.coins == 120)
		-- Quando il guasto passa, le monete arrivano una volta sola.
		cloud.isBroken = false
		server.close()
		assert(cloud.saved[KEY].Data.coins == 150 and cloud.saved[KEY].Data.races == 2)
	end,

	["se i dati non si caricano si esce, senza ripartire da zero"] = function()
		local cloud = newCloudWithCoins(120)
		local server = newServer(cloud)
		cloud.isBroken = true
		local player = server.join()
		assert(not server.dataService.waitForData(player))
		assert(player.kickMessage == Texts.DATA_NOT_LOADED)
		assert(#server.warnings > 0 and #server.updates == 0)
		assert(not giveCoins(server, player, 30))
		cloud.isBroken = false
		server.close()
		assert(cloud.saved[KEY].Data.coins == 120)
	end,

	["due sessioni insieme non duplicano né perdono monete"] = function()
		local cloud = newCloudWithCoins(120)
		local firstServer, secondServer = newServer(cloud), newServer(cloud)
		local firstPlayer = firstServer.join()
		assert(firstServer.dataService.waitForData(firstPlayer))
		giveCoins(firstServer, firstPlayer, 30)
		local secondPlayer = secondServer.join()
		assert(secondServer.dataService.waitForData(secondPlayer))
		assert(firstPlayer.kickMessage == Texts.DATA_SESSION_ENDED)
		assert(not giveCoins(firstServer, firstPlayer, 1000))
		assert(secondServer.updates[1].coins == 150)
		firstServer.close()
		secondServer.close()
		assert(cloud.saved[KEY].Data.coins == 150)
	end,

	["chi ha dati vecchi riceve i campi nuovi e tiene i suoi"] = function()
		local cloud = newCloudWithCoins(120)
		local data = cloud.saved[KEY].Data
		data.dailyGift = nil
		data.settings.quality = nil
		data.settings.music = 0.5
		data.ownedCars = { "Rusty", "Bubble" }
		local server = newServer(cloud)
		assert(server.dataService.waitForData(server.join()))
		local loaded = server.updates[1]
		assert(loaded.dailyGift.count == 0 and loaded.settings.quality == "Auto")
		assert(loaded.settings.music == 0.5 and #loaded.ownedCars == 2 and loaded.coins == 120)
		server.close()
	end,
}

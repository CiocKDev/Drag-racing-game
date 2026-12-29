-- Prova code e gara sul server: QueueService e RaceService veri, con giocatori, rete e orologio finti.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local NextGoal = require("../src/ReplicatedStorage/Shared/NextGoal")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RaceRules = require("../src/ReplicatedStorage/Shared/RaceRules")
local RewardConfig = require("../src/ReplicatedStorage/Shared/RewardConfig")
local SouvenirConfig = require("../src/ReplicatedStorage/Shared/SouvenirConfig")
local UpgradeConfig = require("../src/ReplicatedStorage/Shared/UpgradeConfig")

local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local SERVICES_PATH = "src/ServerScriptService/Services"

local function newSignal()
	local listeners = {}
	return {
		Connect = function(_, listener)
			table.insert(listeners, listener)
		end,
		fire = function(...)
			for _, listener in listeners do
				listener(...)
			end
		end,
	}
end

local function newServer()
	-- messages: ciò che ogni giocatore riceve, in ordine.
	local server = { now = 1000, messages = {}, hasData = true }
	local delayed = {}
	local remotes = {}
	for _, name in { "JoinQueue", "RaceReady", "Click", "ForceEvent" } do
		remotes[name] = { OnServerEvent = newSignal() }
	end
	for _, name in { "RaceSetup", "RaceStart", "ClickResult", "LuckReveal", "RaceResult" } do
		remotes[name] = {
			FireClient = function(_, player, ...)
				table.insert(server.messages[player], { name = name, arguments = { ... } })
			end,
		}
	end
	remotes.SelectPaint = {}
	local players = { PlayerRemoving = newSignal() }
	local services = {
		Players = players,
		RunService = {
			IsStudio = function()
				return false
			end,
		},
		ReplicatedStorage = {
			Remotes = remotes,
			Shared = {
				LuckConfig = LuckConfig,
				NextGoal = NextGoal,
				PlayerData = PlayerData,
				RaceConfig = RaceConfig,
				RaceMath = RaceMath,
				RaceRules = RaceRules,
				RewardConfig = RewardConfig,
				SouvenirConfig = SouvenirConfig,
				Types = {},
				UpgradeConfig = UpgradeConfig,
				ZoneConfig = ZoneConfig,
			},
		},
	}
	local modules = {
		DataService = {
			waitForData = function()
				return server.hasData
			end,
			getData = function(player)
				return if server.hasData then player.data else nil
			end,
			changeData = function(player, change)
				return if server.hasData then change(player.data) else nil
			end,
			addRace = function(player, ...)
				PlayerData.addRace(player.data, ...)
				return true
			end,
		},
		MessageLimiter = {
			canSend = function()
				return true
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
		workspace = {
			GetServerTimeNow = function()
				return server.now
			end,
		},
		Random = {
			new = function()
				return {
					NextNumber = function()
						return 0.5
					end,
				}
			end,
		},
		task = {
			delay = function(seconds, callback, ...)
				local arguments = { ... }
				table.insert(delayed, {
					at = server.now + math.max(seconds, 0),
					run = function()
						callback(table.unpack(arguments))
					end,
				})
			end,
		},
		-- I moduli finti sono già tabelle.
		require = function(module)
			return module
		end,
	}
	for _, name in { "AlbumService", "RaceService", "QueueService" } do
		local source = fs.readFile(`{SERVICES_PATH}/{name}.luau`)
		modules[name] = luau.load(source, { debugName = name, environment = environment })()
		if modules[name].init then
			modules[name].init()
		end
	end

	-- Fa passare il tempo ed esegue nell'ordine giusto ciò che era in attesa.
	function server.advance(seconds)
		local endAt = server.now + seconds
		while true do
			table.sort(delayed, function(a, b)
				return a.at < b.at
			end)
			if not delayed[1] or delayed[1].at > endAt then
				break
			end
			local nextCall = table.remove(delayed, 1)
			server.now = nextCall.at
			nextCall.run()
		end
		server.now = endAt
	end

	function server.join(userId)
		local player = { UserId = userId, data = PlayerData.new() }
		server.messages[player] = {}
		return player
	end

	function server.send(remoteName, player, ...)
		remotes[remoteName].OnServerEvent.fire(player, ...)
	end

	-- Per le RemoteFunction: restituisce la risposta del server.
	function server.invoke(remoteName, player, ...)
		return remotes[remoteName].OnServerInvoke(player, ...)
	end

	function server.leave(player)
		players.PlayerRemoving.fire(player)
	end

	-- L'ultimo messaggio di questo tipo ricevuto dal giocatore.
	function server.getLast(player, messageName)
		local last = nil
		for _, message in server.messages[player] do
			if message.name == messageName then
				last = message.arguments
			end
		end
		return last
	end

	function server.count(player, messageName)
		local count = 0
		for _, message in server.messages[player] do
			if message.name == messageName then
				count += 1
			end
		end
		return count
	end

	return server
end

-- Fa partire una corsa con una partenza esatta; poi il giocatore non cambia più marcia.
local function startRace(server, player)
	server.send("JoinQueue", player, "Solo")
	local raceId = server.getLast(player, "RaceSetup")[1]
	server.send("RaceReady", player, raceId)
	local greenAt = server.getLast(player, "RaceStart")[2]
	server.advance(greenAt - server.now)
	server.send("Click", player, raceId, 0, greenAt - RaceConfig.IDEAL_HOLD_SECONDS, nil)
end

return {
	["l'arco SOLO fa partire una corsa, e chi resta in lobby non ne riceve nulla"] = function()
		local server = newServer()
		local racer, visitor = server.join(1), server.join(2)
		server.send("JoinQueue", racer, "Solo")
		assert(server.count(racer, "RaceSetup") == 1, "La corsa non è partita")
		server.advance(60)
		assert(server.count(racer, "RaceStart") == 1, "Il semaforo non è partito")
		assert(server.count(racer, "RaceResult") == 1, "La corsa non è finita")
		assert(#server.messages[visitor] == 0, "Chi è in lobby riceve la gara di un altro")
	end,

	["due richieste insieme fanno una corsa sola; a corsa finita si può rigiocare"] = function()
		local server = newServer()
		local racer = server.join(1)
		server.send("JoinQueue", racer, "Solo")
		server.send("JoinQueue", racer, "Solo")
		assert(server.count(racer, "RaceSetup") == 1, "Due corse insieme")
		server.advance(60)
		server.send("JoinQueue", racer, "Solo")
		assert(server.count(racer, "RaceSetup") == 2, "Non si può rigiocare")
	end,

	["due giocatori in Solo hanno ognuno la propria corsa"] = function()
		local server = newServer()
		local first, second = server.join(1), server.join(2)
		server.send("JoinQueue", first, "Solo")
		server.send("JoinQueue", second, "Solo")
		server.advance(60)
		for _, player in { first, second } do
			assert(server.count(player, "RaceResult") == 1)
			local setups = server.messages[player][1].arguments[2]
			assert(#setups == 1 and setups[1].userId == player.UserId, "Vede l'auto di un altro")
		end
	end,

	["chi parte riceve un souvenir della zona in cui si ferma, e lo ritrova nell'Album"] = function()
		local server = newServer()
		local racer = server.join(1)
		startRace(server, racer)
		server.advance(60)
		local result = server.getLast(racer, "RaceResult")[2][1]
		assert(result.distance > 0, "L'auto non è partita")
		local souvenir = assert(result.souvenir, "Nessun souvenir")
		local isInZone = false
		for _, candidate in SouvenirConfig.SOUVENIRS[ZoneConfig.getZoneAt(result.distance).id] do
			isInZone = isInZone or candidate.id == souvenir.souvenirId
		end
		assert(isInZone, `{souvenir.souvenirId} non è della zona raggiunta`)
		local versions = racer.data.souvenirs[souvenir.souvenirId]
		assert(versions and versions[1] == souvenir.version, "Non è nell'Album")
	end,

	["senza click o uscendo a metà corsa non arriva nessun souvenir"] = function()
		local server = newServer()
		local idle, leaver = server.join(1), server.join(2)
		server.send("JoinQueue", idle, "Solo")
		server.advance(60)
		assert(server.getLast(idle, "RaceResult")[2][1].souvenir == nil, "Souvenir senza click")
		assert(next(idle.data.souvenirs) == nil)

		startRace(server, leaver)
		server.advance(5)
		server.leave(leaver)
		server.advance(60)
		assert(server.count(leaver, "RaceResult") == 0, "La corsa è finita lo stesso")
		assert(next(leaver.data.souvenirs) == nil, "Souvenir a chi è uscito")
	end,

	["il server rifiuta una vernice non sbloccata, inventata o di tipo sbagliato"] = function()
		local server = newServer()
		local racer = server.join(1)
		assert(server.invoke("SelectPaint", racer, "PolarFrost") == "PaintLocked")
		for _, paintId in { "Boh", 1, 0 / 0, {}, true } do
			assert(server.invoke("SelectPaint", racer, paintId) == "Unavailable")
		end
		assert(server.invoke("SelectPaint", racer, nil) == "Unavailable")
		assert(racer.data.selectedPaint == "")
		server.hasData = false
		assert(server.invoke("SelectPaint", racer, "") == "Unavailable")
	end,

	["la vernice scelta arriva in gara e non cambia distanza, fortuna o monete"] = function()
		local results = {}
		for _, paintId in { "", "PolarFrost" } do
			local server = newServer()
			local racer = server.join(1)
			racer.data.paints = { "PolarFrost" }
			assert(server.invoke("SelectPaint", racer, paintId) == "Done")
			startRace(server, racer)
			server.advance(60)
			assert(server.getLast(racer, "RaceSetup")[2][1].paintId == paintId)
			table.insert(results, server.getLast(racer, "RaceResult")[2][1])
		end
		local original, painted = results[1], results[2]
		assert(original.distance > 0 and original.distance == painted.distance)
		assert(original.rarity == painted.rarity and original.eventId == painted.eventId)
		assert(original.reward.distanceCoins == painted.reward.distanceCoins)
	end,

	["chi completa la pagina a fine corsa riceve l'annuncio della vernice"] = function()
		local server = newServer()
		local racer = server.join(1)
		-- Una prima corsa dice quale souvenir esce: qui il caso è sempre lo stesso.
		startRace(server, racer)
		server.advance(60)
		local first = server.getLast(racer, "RaceResult")[2][1]
		assert(first.souvenir.unlockedPaintId == nil)
		local zoneId = ZoneConfig.getZoneAt(first.distance).id
		racer.data.souvenirs = {}
		for _, souvenir in SouvenirConfig.SOUVENIRS[zoneId] do
			if souvenir.id ~= first.souvenir.souvenirId then
				racer.data.souvenirs[souvenir.id] = { "Normal" }
			end
		end
		startRace(server, racer)
		server.advance(60)
		local paintId = SouvenirConfig.getZonePaint(zoneId).id
		local souvenir = server.getLast(racer, "RaceResult")[2][1].souvenir
		assert(souvenir.unlockedPaintId == paintId, "Vernice non annunciata")
		assert(server.invoke("SelectPaint", racer, paintId) == "Done")
	end,

	["il premio di una zona arriva una volta sola, con il traguardo successivo"] = function()
		local server = newServer()
		local racer = server.join(1)
		-- Con l'auto più forte anche una corsa senza cambi supera la prima zona.
		racer.data.ownedCars, racer.data.selectedCar = { "Rusty", "NovaPrime" }, "NovaPrime"
		local results = {}
		for attempt = 1, 2 do
			startRace(server, racer)
			server.advance(60)
			results[attempt] = server.getLast(racer, "RaceResult")[2][1]
		end
		local zoneIndex = ZoneConfig.getZoneIndexAt(results[1].distance)
		assert(zoneIndex > 1, `solo {results[1].distance} m`)
		local expectedCoins = 0
		for index = 2, zoneIndex do
			expectedCoins += RewardConfig.getZoneCoins(ZoneConfig.getZoneStart(index))
		end
		assert(results[1].reward.zoneCoins == expectedCoins)
		assert(results[2].reward.zoneCoins == 0, "Premio dato due volte")
		assert(#racer.data.zonesDiscovered == zoneIndex)
		assert(results[1].nextGoal and results[2].nextGoal, "Nessun traguardo")
		local totalCoins = 0
		for _, result in results do
			totalCoins += RewardConfig.getTotalCoins(result.reward) + result.souvenir.duplicateCoins
		end
		assert(racer.data.coins == totalCoins)
	end,

	["chi non parte non vede nessun traguardo"] = function()
		local server = newServer()
		local idle = server.join(1)
		server.send("JoinQueue", idle, "Solo")
		server.advance(60)
		assert(server.getLast(idle, "RaceResult")[2][1].nextGoal == nil)
	end,

	["modalità chiuse o inventate e dati mancanti non fanno partire nulla"] = function()
		local server = newServer()
		local racer = server.join(1)
		for _, mode in { "Duel", "Multiplayer", "solo", 1, {} } do
			server.send("JoinQueue", racer, mode)
		end
		server.send("JoinQueue", racer, nil)
		server.hasData = false
		server.send("JoinQueue", racer, "Solo")
		server.advance(60)
		assert(#server.messages[racer] == 0, "È partita una corsa")
	end,
}

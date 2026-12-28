-- Prova code e gara sul server: QueueService e RaceService veri, con giocatori, rete e orologio finti.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RaceRules = require("../src/ReplicatedStorage/Shared/RaceRules")
local RewardConfig = require("../src/ReplicatedStorage/Shared/RewardConfig")
local UpgradeConfig = require("../src/ReplicatedStorage/Shared/UpgradeConfig")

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
				PlayerData = PlayerData,
				RaceConfig = RaceConfig,
				RaceMath = RaceMath,
				RaceRules = RaceRules,
				RewardConfig = RewardConfig,
				Types = {},
				UpgradeConfig = UpgradeConfig,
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
			addRace = function()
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
	for _, name in { "RaceService", "QueueService" } do
		local source = fs.readFile(`{SERVICES_PATH}/{name}.luau`)
		modules[name] = luau.load(source, { debugName = name, environment = environment })()
		modules[name].init()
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

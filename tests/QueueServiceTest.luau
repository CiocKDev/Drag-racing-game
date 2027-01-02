-- Prova code e gara sul server: QueueService e RaceService veri, con giocatori, rete e orologio finti.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local FriendRaceRules = require("../src/ReplicatedStorage/Shared/FriendRaceRules")
local GhostConfig = require("../src/ReplicatedStorage/Shared/GhostConfig")
local GhostRun = require("../src/ReplicatedStorage/Shared/GhostRun")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local NextGoal = require("../src/ReplicatedStorage/Shared/NextGoal")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RacePrediction = require("../src/ReplicatedStorage/Shared/RacePrediction")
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

-- Numeri casuali sempre uguali.
local function newRandom(seed: number): () -> number
	local value = seed
	return function(): number
		value = (value * 16807) % 2147483647
		return value / 2147483647
	end
end

-- isStudio: solo lì si può scegliere l'evento.
local function newServer(isStudio: boolean?)
	-- messages: ciò che ogni giocatore riceve, in ordine.
	local server = { now = 1000, messages = {}, hasData = true }
	local delayed = {}
	local remotes = {}
	for _, name in { "JoinQueue", "LeaveQueue", "RaceReady", "Click", "ForceEvent" } do
		remotes[name] = { OnServerEvent = newSignal() }
	end
	for _, name in { "CreatePrivateRace", "JoinPrivateRace", "StartPrivateRace" } do
		remotes[name] = {}
	end
	for _, name in
		{
			"QueueUpdate",
			"RaceSetup",
			"RaceStart",
			"ClickResult",
			"LuckReveal",
			"RaceResult",
			"PrivateRaceUpdate",
		}
	do
		remotes[name] = {
			FireClient = function(_, player, ...)
				table.insert(server.messages[player], { name = name, arguments = { ... } })
			end,
		}
	end
	remotes.SelectPaint = {}
	local present = {}
	local players = {
		PlayerRemoving = newSignal(),
		GetPlayers = function()
			return present
		end,
	}
	local services = {
		Players = players,
		DataStoreService = {},
		RunService = {
			IsStudio = function()
				return isStudio == true
			end,
		},
		ReplicatedStorage = {
			Remotes = remotes,
			Shared = {
				CarConfig = CarConfig,
				FriendRaceRules = FriendRaceRules,
				GhostConfig = GhostConfig,
				GhostRun = GhostRun,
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
				if server.whileLoading then
					server.whileLoading()
				end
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
					NextInteger = function(_, minimum)
						return minimum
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
	for _, name in { "AlbumService", "GhostService", "RaceService", "QueueService" } do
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
		local player = { UserId = userId, DisplayName = `Pilota{userId}`, data = PlayerData.new() }
		server.messages[player] = {}
		table.insert(present, player)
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
		table.remove(present, table.find(present, player))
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

	-- Mette tra le ombre count corse di altri giocatori, con id da 1001 in su.
	function server.addGhosts(count)
		local ghostRandom = newRandom(7)
		local ghosts = {}
		while #ghosts < count do
			local id = 1001 + #ghosts
			local ghost = GhostRun.simulate(id, `Ombra{id}`, "Rusty", 0.1, ghostRandom)
			if ghost then
				ghost.recordedAt = os.time()
				modules.GhostService.addRun(ghost)
				table.insert(ghosts, ghost)
			end
		end
		return ghosts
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

-- Mette due giocatori nella coda 1v1 e porta la gara fino al verde. Restituisce id e istante del verde.
local function startDuel(server, first, second): (number, number)
	server.send("JoinQueue", first, "Duel")
	server.send("JoinQueue", second, "Duel")
	local raceId = server.getLast(first, "RaceSetup")[1]
	server.send("RaceReady", first, raceId)
	server.send("RaceReady", second, raceId)
	local greenAt = server.getLast(first, "RaceStart")[2]
	server.advance(greenAt - server.now)
	return raceId, greenAt
end

-- Mette in coda per il Multiplayer count giocatori nuovi, con id da firstId in su.
local function joinGroup(server, firstId: number, count: number)
	local players = {}
	for index = 1, count do
		players[index] = server.join(firstId + index - 1)
		server.send("JoinQueue", players[index], "Multiplayer")
	end
	return players
end

-- Tutti hanno caricato: porta la gara fino al verde. Restituisce id e istante del verde.
local function startGroup(server, players): (number, number)
	local raceId = server.getLast(players[1], "RaceSetup")[1]
	for _, player in players do
		server.send("RaceReady", player, raceId)
	end
	local greenAt = server.getLast(players[1], "RaceStart")[2]
	server.advance(greenAt - server.now)
	return raceId, greenAt
end

local function pressStart(server, player, raceId: number, greenAt: number, errorSeconds: number)
	local pressedAt = greenAt - RaceConfig.IDEAL_HOLD_SECONDS + errorSeconds
	server.send("Click", player, raceId, 0, pressedAt, nil)
end

-- Fa un cambio con quell'errore rispetto al momento esatto, ricavato dai messaggi del server.
local function shiftAt(server, player, raceId: number, greenAt: number, gear: number, at: number)
	server.advance(greenAt + at - server.now)
	server.send("Click", player, raceId, gear, greenAt + at)
end

-- I metri di ownerId come li ricostruisce il client che ha ricevuto questi messaggi.
local function replayDistance(server, viewer, ownerId: number): number
	local setups = server.getLast(viewer, "RaceSetup")[2]
	local greenAt = server.getLast(viewer, "RaceStart")[2]
	local prediction = nil
	local lastSeconds = 0
	for _, message in server.messages[viewer] do
		local arguments = message.arguments
		if message.name == "ClickResult" and arguments[2] == ownerId then
			local clickNumber, clickSeconds, rarity =
				arguments[3], arguments[4] - greenAt, arguments[5]
			if clickNumber == 0 then
				for _, setup in setups do
					if setup.userId == ownerId then
						local car = UpgradeConfig.getUpgradedCar(
							CarConfig.CARS[setup.carId],
							setup.upgrades
						)
						prediction = RacePrediction.newOpponent(car, rarity, arguments[6] == true)
					end
				end
			elseif rarity then
				-- Arriva in ritardo: intanto il client ha già disegnato qualche istante in più.
				lastSeconds = clickSeconds + 0.7
				RaceMath.advance(prediction.run, lastSeconds)
				RacePrediction.addOpponentClick(
					prediction,
					clickNumber,
					clickSeconds,
					rarity,
					lastSeconds
				)
			end
		elseif message.name == "LuckReveal" and arguments[2] == ownerId then
			RacePrediction.revealLuck(prediction, arguments[3], RaceConfig.DURATION_SECONDS)
		end
	end
	local run = assert(prediction, "Partenza mai comunicata").run
	RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
	return RaceMath.getVisualDistance(run, RaceMath.getFinishSeconds(run))
end

-- Gara tra amici tra due giocatori: il padrone la crea, l'invitato entra, il padrone la fa partire.
-- Porta la gara fino al verde. Restituisce id della gara e istante del verde.
local function startFriendDuel(server, host, guest): (number, number)
	local privateRaceId = server.invoke("CreatePrivateRace", host, { guest.UserId })
	assert(privateRaceId ~= nil, "la gara tra amici non si è creata")
	assert(server.invoke("JoinPrivateRace", guest, privateRaceId), "l'invitato non è entrato")
	assert(server.invoke("StartPrivateRace", host, privateRaceId), "la gara non è partita")
	local raceId = server.getLast(host, "RaceSetup")[1]
	server.send("RaceReady", host, raceId)
	server.send("RaceReady", guest, raceId)
	local greenAt = server.getLast(host, "RaceStart")[2]
	server.advance(greenAt - server.now)
	return raceId, greenAt
end

return {
	["chi ha tagliato il traguardo può subito invitare, anche se l'avversario corre ancora"] = function()
		local server = newServer(true)
		local first, second, friend = server.join(1), server.join(2), server.join(3)
		local raceId, greenAt = startDuel(server, first, second)
		-- Il secondo ha un evento lungo: finisce dopo il primo, la gara resta aperta.
		server.send("ForceEvent", second, "CrazyRocket")
		pressStart(server, first, raceId, greenAt, 0)
		pressStart(server, second, raceId, greenAt, 0)
		server.advance(RaceConfig.DURATION_SECONDS + 1 - (server.now - greenAt))
		assert(server.count(first, "RaceResult") == 0, "La gara è già finita per tutti")
		local privateRaceId = server.invoke("CreatePrivateRace", first, { friend.UserId })
		assert(privateRaceId ~= nil, "Dopo il traguardo non si può invitare")
	end,

	["1v1: due giocatori in coda partono insieme, in corsie diverse e con lo stesso verde"] = function()
		local server = newServer()
		local first, second = server.join(1), server.join(2)
		server.send("JoinQueue", first, "Duel")
		server.advance(30)
		assert(#server.messages[first] == 0, "È partito da solo")
		server.send("JoinQueue", second, "Duel")
		for _, player in { first, second } do
			local setup = server.getLast(player, "RaceSetup")
			assert(#setup[2] == 2 and setup[3] == "Duel")
			assert(setup[2][1].lane ~= setup[2][2].lane, "Stessa corsia")
			assert(setup[2][2].name == "Pilota2")
		end
		local raceId = server.getLast(first, "RaceSetup")[1]
		server.send("RaceReady", first, raceId)
		assert(server.count(first, "RaceStart") == 0, "Non ha aspettato l'altro")
		server.send("RaceReady", second, raceId)
		local greenAt = server.getLast(first, "RaceStart")[2]
		assert(greenAt == server.getLast(second, "RaceStart")[2], "Due semafori diversi")
	end,

	["1v1: si esce dalla coda, si passa al Solo e chi lascia il server non viene abbinato"] = function()
		local server = newServer()
		local quitter, soloist, leaver, waiting =
			server.join(1), server.join(2), server.join(3), server.join(4)
		server.send("JoinQueue", quitter, "Duel")
		server.send("LeaveQueue", quitter)
		server.send("JoinQueue", soloist, "Duel")
		server.send("JoinQueue", soloist, "Solo")
		assert(#server.getLast(soloist, "RaceSetup")[2] == 1)
		server.send("JoinQueue", leaver, "Duel")
		server.leave(leaver)
		server.send("JoinQueue", waiting, "Duel")
		server.send("JoinQueue", waiting, "Duel")
		assert(server.count(waiting, "RaceSetup") == 0, "Abbinato a chi non c'è, o a sé stesso")
		assert(server.count(quitter, "RaceSetup") == 0, "Era uscito dalla coda")
		server.send("JoinQueue", quitter, "Duel")
		assert(server.count(waiting, "RaceSetup") == 1 and server.count(quitter, "RaceSetup") == 1)
	end,

	["1v1: chi esce dalla coda mentre i suoi dati si caricano non ci finisce lo stesso"] = function()
		local server = newServer()
		local quitter, other = server.join(1), server.join(2)
		server.whileLoading = function()
			server.whileLoading = nil
			server.send("LeaveQueue", quitter)
		end
		server.send("JoinQueue", quitter, "Duel")
		server.send("JoinQueue", other, "Duel")
		assert(server.count(other, "RaceSetup") == 0)
	end,

	["1v1: stessa classifica e stessi metri per tutti, e paga solo la vittoria"] = function()
		local server = newServer()
		local winner, loser = server.join(1), server.join(2)
		local raceId, greenAt = startDuel(server, winner, loser)
		pressStart(server, loser, raceId, greenAt, 0.3)
		pressStart(server, winner, raceId, greenAt, 0)
		local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
		local shiftSeconds = car.gearSeconds[1] - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
		shiftAt(server, winner, raceId, greenAt, 1, shiftSeconds)
		-- Un click rifiutato riguarda solo chi l'ha fatto.
		local loserCount = server.count(loser, "ClickResult")
		server.send("Click", winner, raceId, 1, server.now)
		assert(server.count(loser, "ClickResult") == loserCount)
		assert(server.getLast(winner, "ClickResult")[5] == nil)
		server.advance(60)

		local results = server.getLast(winner, "RaceResult")[2]
		assert(results == server.getLast(loser, "RaceResult")[2], "Classifiche diverse")
		assert(results[1].userId == 1 and results[1].place == 1)
		assert(results[2].userId == 2 and results[2].place == 2)
		assert(results[1].distance > results[2].distance and results[2].distance > 0)
		for _, viewer in { winner, loser } do
			for _, result in results do
				local distance = replayDistance(server, viewer, result.userId)
				assert(math.abs(distance - result.distance) < 0.01, `{distance}, {result.distance}`)
			end
		end

		assert(results[2].reward.distanceCoins == 0 and results[2].reward.eventCoins == 0)
		assert(results[1].reward.recordCoins == 0, "Il premio del record è solo in Solo")
		local solo = RewardConfig.getRaceReward(
			car,
			results[1].eventId,
			results[1].distance,
			results[1].distance,
			RewardConfig.getResultFactor("Solo", 1, 1)
		)
		assert(results[1].reward.distanceCoins > solo.distanceCoins)
		assert(winner.data.wins == 1 and loser.data.wins == 0)
		assert(
			loser.data.races == 1 and results[2].souvenir,
			"Chi perde trova comunque il souvenir"
		)
	end,

	["1v1: con un evento molto raro i risultati aspettano la fine della scena, e i metri sono del server"] = function()
		for _, eventId in { "CrazyRocket", "CosmicPortal" } do
			local server = newServer(true)
			local lucky, other = server.join(1), server.join(2)
			local raceId, greenAt = startDuel(server, lucky, other)
			server.send("ForceEvent", lucky, eventId)
			pressStart(server, lucky, raceId, greenAt, 0)
			pressStart(server, other, raceId, greenAt, 0)
			local event = LuckConfig.getEvent(eventId)
			while server.count(lucky, "LuckReveal") < 2 do
				assert(server.now - greenAt < 60, "fortuna mai rivelata")
				server.advance(0.1)
			end
			-- I cambi sono tutti automatici: tutti e due arrivano all'ultima marcia insieme.
			local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
			local run = RaceMath.newRun(car, { rarity = 2, hasStarted = true, isBurned = false })
			local startSeconds = RaceMath.getLastAutoShiftSeconds(run) + event.suspenseSeconds
			local finishSeconds =
				math.max(startSeconds + event.sceneSeconds, RaceConfig.DURATION_SECONDS)
			assert(finishSeconds > RaceConfig.DURATION_SECONDS, eventId)
			server.advance(greenAt + finishSeconds - 0.05 - server.now)
			assert(server.count(other, "RaceResult") == 0, `{eventId}: risultati in anticipo`)
			server.advance(10)
			local results = server.getLast(other, "RaceResult")[2]
			assert(results == server.getLast(lucky, "RaceResult")[2], "Classifiche diverse")
			assert(results[1].userId == 1 and results[1].eventId == eventId)
			for _, viewer in { lucky, other } do
				local distance = replayDistance(server, viewer, 1)
				assert(math.abs(distance - results[1].distance) < 0.01, eventId)
			end
		end
	end,

	["1v1: chi perde tiene il premio della zona nuova"] = function()
		local server = newServer()
		local winner, loser = server.join(1), server.join(2)
		for _, player in { winner, loser } do
			player.data.ownedCars, player.data.selectedCar = { "Rusty", "NovaPrime" }, "NovaPrime"
		end
		local raceId, greenAt = startDuel(server, winner, loser)
		pressStart(server, winner, raceId, greenAt, 0)
		pressStart(server, loser, raceId, greenAt, 0.3)
		-- Un record di prima dei premi: le zone fin lì si conquistano con questa corsa.
		loser.data.bestDistance = 2000
		server.advance(60)
		local result = server.getLast(loser, "RaceResult")[2][2]
		assert(result.userId == 2 and result.reward.distanceCoins == 0)
		assert(result.reward.zoneCoins > 0, `{result.distance} m`)
	end,

	["1v1: a pari metri è pareggio e pagano tutti e due, più del Solo e meno della vittoria"] = function()
		local server = newServer()
		local first, second = server.join(1), server.join(2)
		local raceId, greenAt = startDuel(server, first, second)
		pressStart(server, first, raceId, greenAt, 0)
		pressStart(server, second, raceId, greenAt, 0)
		server.advance(60)
		for _, result in server.getLast(first, "RaceResult")[2] do
			assert(result.place == 1 and result.isTied)
			assert(result.reward.distanceCoins > 0)
		end
		assert(first.data.coins == second.data.coins)
		assert(first.data.wins == 0 and second.data.wins == 0)
	end,

	["1v1: chi esce è ultimo e senza monete, l'altro finisce la corsa e vince"] = function()
		local server = newServer()
		local stayer, leaver = server.join(1), server.join(2)
		local raceId, greenAt = startDuel(server, stayer, leaver)
		pressStart(server, stayer, raceId, greenAt, 0.3)
		pressStart(server, leaver, raceId, greenAt, 0)
		server.advance(5)
		server.leave(leaver)
		assert(server.count(stayer, "RaceResult") == 0, "La corsa si è interrotta")
		server.advance(60)
		local results = server.getLast(stayer, "RaceResult")[2]
		assert(results[1].userId == 1 and results[1].reward.distanceCoins > 0)
		assert(results[2].hasLeft and results[2].place == 2 and results[2].reward == nil)
		assert(leaver.data.coins == 0 and next(leaver.data.souvenirs) == nil)
		assert(stayer.data.wins == 1)
	end,

	["1v1: se uno esce prima del semaforo l'altro parte senza aspettarlo"] = function()
		local server = newServer()
		local stayer, leaver = server.join(1), server.join(2)
		server.send("JoinQueue", stayer, "Duel")
		server.send("JoinQueue", leaver, "Duel")
		server.send("RaceReady", stayer, server.getLast(stayer, "RaceSetup")[1])
		server.leave(leaver)
		assert(server.count(stayer, "RaceStart") == 1)
		server.advance(60)
		assert(server.count(stayer, "RaceResult") == 1)
	end,

	["1v1: chi non parte può correre di nuovo, anche uscire, e la gara dell'altro non cambia"] = function()
		local distances = {}
		for _, hasOther in { false, true } do
			local server = newServer()
			local racer, idle = server.join(1), server.join(2)
			local raceId, greenAt = startDuel(server, racer, idle)
			pressStart(server, racer, raceId, greenAt, 0)
			server.advance(RaceConfig.FAILED_START_WATCH_SECONDS)
			assert(server.count(racer, "RaceResult") == 0 and server.count(idle, "RaceResult") == 0)
			if hasOther then
				server.send("JoinQueue", idle, "Solo")
				assert(server.count(idle, "RaceSetup") == 2, "È ancora bloccato nella gara")
				server.leave(idle)
			end
			server.advance(60)
			local results = server.getLast(racer, "RaceResult")[2]
			assert(results[1].userId == 1 and results[1].reward.distanceCoins > 0)
			assert(results[2].distance == 0 and results[2].reward == nil)
			assert(results[2].hasLeft == hasOther)
			table.insert(distances, results[1].distance)
		end
		assert(distances[1] == distances[2])
	end,

	["1v1: se non parte nessuno finisce subito, senza monete; il motore bruciato si vede"] = function()
		local server = newServer()
		local burned, idle = server.join(1), server.join(2)
		local raceId, greenAt = startDuel(server, burned, idle)
		server.send("Click", burned, raceId, 0, greenAt - RaceConfig.BURN_HOLD_SECONDS - 0.2, nil)
		local message = server.getLast(idle, "ClickResult")
		assert(message[5] == nil and message[6] == true)
		server.advance(RaceConfig.FAILED_START_WATCH_SECONDS)
		assert(server.count(burned, "RaceResult") == 1 and server.count(idle, "RaceResult") == 1)
		assert(burned.data.coins == 0 and idle.data.coins == 0)
		server.send("JoinQueue", burned, "Duel")
		server.send("JoinQueue", idle, "Duel")
		assert(server.count(burned, "RaceSetup") == 2, "RIGIOCA non rimette in coda")
	end,

	["1v1: quattro giocatori fanno due gare, e nessuna riceve messaggi dell'altra"] = function()
		local server = newServer()
		local players = {}
		for userId = 1, 4 do
			players[userId] = server.join(userId)
			server.send("JoinQueue", players[userId], "Duel")
		end
		server.advance(60)
		for _, player in players do
			local raceId = server.getLast(player, "RaceSetup")[1]
			assert(server.count(player, "RaceResult") == 1)
			for _, message in server.messages[player] do
				assert(message.arguments[1] == raceId)
			end
		end
	end,

	["Multiplayer: con il minimo parte un conto alla rovescia, che tutti vedono"] = function()
		local server = newServer()
		local minRacers = RaceConfig.MULTIPLAYER_MIN_RACERS
		local players = joinGroup(server, 1, minRacers - 1)
		server.advance(100)
		local update = server.getLast(players[1], "QueueUpdate")
		assert(update[1] == minRacers - 1 and update[2] == nil)
		local last = joinGroup(server, minRacers, 1)[1]
		table.insert(players, last)
		for _, player in players do
			update = server.getLast(player, "QueueUpdate")
			assert(update[1] == minRacers)
			assert(update[2] == server.now + RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS)
		end
		server.advance(RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS - 0.1)
		assert(server.count(last, "RaceSetup") == 0, "Partita prima del tempo")
		server.advance(0.1)
		for _, player in players do
			local setup = server.getLast(player, "RaceSetup")
			assert(#setup[2] == minRacers and setup[3] == "Multiplayer")
		end
		server.advance(60)
		assert(server.count(last, "RaceResult") == 1)
		assert(server.count(last, "RaceSetup") == 1)
	end,

	["Multiplayer: a gruppo pieno si parte subito, in corsie diverse; chi avanza aspetta"] = function()
		local server = newServer()
		local maxRacers = RaceConfig.MULTIPLAYER_MAX_RACERS
		local players = joinGroup(server, 1, maxRacers)
		local lanes = {}
		for _, setup in server.getLast(players[1], "RaceSetup")[2] do
			assert(setup.lane >= 1 and setup.lane <= RaceConfig.LANE_COUNT)
			assert(not lanes[setup.lane], "Stessa corsia")
			lanes[setup.lane] = true
		end
		local late = joinGroup(server, maxRacers + 1, 1)[1]
		assert(server.getLast(late, "QueueUpdate")[1] == 1)
		server.advance(60)
		assert(server.count(late, "RaceSetup") == 0, "Il vecchio conto è rimasto attivo")
		for _, player in players do
			assert(
				server.count(player, "RaceSetup") == 1 and server.count(player, "RaceResult") == 1
			)
		end
	end,

	["Multiplayer: chi esce dalla coda ferma il conto, che poi riparte da capo"] = function()
		local server = newServer()
		local players = joinGroup(server, 1, RaceConfig.MULTIPLAYER_MIN_RACERS)
		server.advance(RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS - 1)
		server.send("LeaveQueue", players[2])
		local update = server.getLast(players[1], "QueueUpdate")
		assert(update[1] == #players - 1 and update[2] == nil, "Il conto continua")
		server.send("JoinQueue", players[2], "Multiplayer")
		server.advance(RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS - 0.1)
		assert(server.count(players[1], "RaceSetup") == 0, "È valso il conto annullato")
		server.leave(players[3])
		server.advance(60)
		assert(server.count(players[1], "RaceSetup") == 0, "Partita sotto il minimo")
		server.send("JoinQueue", players[1], "Solo")
		assert(#server.getLast(players[1], "RaceSetup")[2] == 1)
		assert(server.getLast(players[2], "QueueUpdate")[1] == 1)
	end,

	["Multiplayer: stessa classifica e stessi metri per tutti, e pagano i primi 3 su 5"] = function()
		local server = newServer()
		local players = joinGroup(server, 1, RaceConfig.MULTIPLAYER_MAX_RACERS)
		local raceId, greenAt = startGroup(server, players)
		-- Tutti con la stessa partenza: la distanza la decide quanto è preciso il primo cambio.
		for _, player in players do
			pressStart(server, player, raceId, greenAt, 0)
		end
		local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
		local idealSeconds = car.gearSeconds[1] - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
		for index = #players, 1, -1 do
			local errorSeconds = (index - 1) * 0.03
			shiftAt(server, players[index], raceId, greenAt, 1, idealSeconds - errorSeconds)
		end
		server.advance(60)
		local results = server.getLast(players[1], "RaceResult")[2]
		assert(#results == #players)
		for place, result in results do
			assert(result.userId == place and result.place == place, `{place}: {result.userId}`)
			assert((result.reward.distanceCoins > 0) == (place <= 3), `Posto {place}`)
			assert(players[place].data.wins == (if place == 1 then 1 else 0))
		end
		for _, viewer in players do
			assert(server.getLast(viewer, "RaceResult")[2] == results, "Classifiche diverse")
			for _, result in results do
				local distance = replayDistance(server, viewer, result.userId)
				assert(math.abs(distance - result.distance) < 0.01)
			end
		end
	end,

	["Multiplayer: più uscite, in momenti diversi, non bloccano la gara"] = function()
		local server = newServer()
		local players = joinGroup(server, 1, RaceConfig.MULTIPLAYER_MAX_RACERS)
		local raceId = server.getLast(players[1], "RaceSetup")[1]
		-- Uno mentre si carica: gli altri partono senza aspettarlo.
		for index = 1, 4 do
			server.send("RaceReady", players[index], raceId)
		end
		assert(server.count(players[1], "RaceStart") == 0)
		server.leave(players[5])
		local greenAt = server.getLast(players[1], "RaceStart")[2]
		-- Uno al semaforo, uno in corsa e uno dopo il tempo degli altri cambi.
		server.leave(players[4])
		server.advance(greenAt - server.now)
		for index = 1, 3 do
			pressStart(server, players[index], raceId, greenAt, 0)
		end
		server.advance(3)
		server.leave(players[3])
		server.advance(9)
		server.leave(players[2])
		server.advance(60)
		assert(server.count(players[1], "RaceResult") == 1, "Gara bloccata")
		local results = server.getLast(players[1], "RaceResult")[2]
		assert(results[1].userId == 1 and not results[1].isTied)
		assert(results[1].reward.distanceCoins > 0 and players[1].data.wins == 1)
		for index = 2, 5 do
			assert(results[index].hasLeft and results[index].reward == nil)
			assert(players[index].data.coins == 0)
		end
	end,

	["Multiplayer: se escono tutti il server resta pronto per altre gare"] = function()
		local server = newServer()
		local players = joinGroup(server, 1, RaceConfig.MULTIPLAYER_MAX_RACERS)
		for _, player in players do
			server.leave(player)
		end
		server.advance(60)
		local others = joinGroup(server, 11, RaceConfig.MULTIPLAYER_MAX_RACERS)
		server.advance(60)
		assert(server.count(others[1], "RaceResult") == 1)
	end,

	["gare contemporanee di ogni modalità non si vedono e non si disturbano"] = function()
		local function runGroup(hasOthers: boolean): number
			local server = newServer()
			local groups = { joinGroup(server, 1, RaceConfig.MULTIPLAYER_MAX_RACERS) }
			if hasOthers then
				table.insert(groups, joinGroup(server, 11, RaceConfig.MULTIPLAYER_MAX_RACERS))
				local duelists = { server.join(21), server.join(22) }
				for _, player in duelists do
					server.send("JoinQueue", player, "Duel")
				end
				table.insert(groups, duelists)
			end
			local raceId, greenAt = startGroup(server, groups[1])
			pressStart(server, groups[1][1], raceId, greenAt, 0)
			server.advance(5)
			if hasOthers then
				-- Un click con l'id della gara di un altro non fa nulla, e nemmeno chi esce.
				server.send("Click", groups[2][1], raceId, 1, server.now)
				server.leave(groups[2][2])
			end
			server.advance(60)
			local raceIds = {}
			for _, group in groups do
				local groupRaceId = server.getLast(group[1], "RaceSetup")[1]
				assert(not raceIds[groupRaceId], "Due gruppi nella stessa gara")
				raceIds[groupRaceId] = true
				for _, player in group do
					for _, message in server.messages[player] do
						assert(
							message.name == "QueueUpdate" or message.arguments[1] == groupRaceId,
							"È arrivato un messaggio di un'altra gara"
						)
					end
				end
				assert(server.count(group[1], "RaceResult") == 1)
			end
			return server.getLast(groups[1][1], "RaceResult")[2][1].distance
		end
		assert(runGroup(false) == runGroup(true))
	end,

	["1v1: se non arriva nessuno l'avversario è un'ombra, che il client rifà metro per metro"] = function()
		local server = newServer()
		local racer = server.join(1)
		local ghosts = server.addGhosts(8)
		server.send("JoinQueue", racer, "Duel")
		server.advance(GhostConfig.WAIT_SECONDS - 0.1)
		assert(server.count(racer, "RaceSetup") == 0, "Non ha aspettato un giocatore vero")
		server.advance(0.1)
		local setups = server.getLast(racer, "RaceSetup")[2]
		assert(#setups == 2 and setups[1].lane ~= setups[2].lane)
		assert(setups[2].userId > 1000 and setups[2].name == `Ombra{setups[2].userId}`)
		local raceId = server.getLast(racer, "RaceSetup")[1]
		server.send("RaceReady", racer, raceId)
		local greenAt = server.getLast(racer, "RaceStart")[2]
		server.advance(greenAt - server.now)
		pressStart(server, racer, raceId, greenAt, 0)
		assert(server.count(racer, "LuckReveal") == 0, "Si saprebbe già come va a finire")
		server.advance(60)
		local results = server.getLast(racer, "RaceResult")[2]
		assert(#results == 2 and server.count(racer, "RaceResult") == 1)
		for _, result in results do
			local distance = replayDistance(server, racer, result.userId)
			assert(math.abs(distance - result.distance) < 0.01, `{distance}, {result.distance}`)
		end
		local ghost = ghosts[setups[2].userId - 1000]
		local ghostResult = if results[1].userId == 1 then results[2] else results[1]
		assert(ghostResult.distance == ghost.luckResult.distance)
		assert(ghostResult.reward == nil and racer.data.rankedRaces == 1)
		assert(math.abs(racer.data.rankedStreak) == 1)
	end,

	["1v1: un giocatore vero che arriva in tempo prende il posto dell'ombra"] = function()
		local server = newServer()
		local first, second = server.join(1), server.join(2)
		server.addGhosts(8)
		server.send("JoinQueue", first, "Duel")
		server.advance(GhostConfig.WAIT_SECONDS - 1)
		server.send("JoinQueue", second, "Duel")
		server.advance(60)
		assert(server.count(first, "RaceSetup") == 1 and server.count(second, "RaceSetup") == 1)
		assert(server.getLast(first, "RaceSetup")[2][2].userId == 2)
	end,

	["1v1: chi esce dalla coda o ci rientra non parte con l'attesa di prima"] = function()
		local server = newServer()
		local racer = server.join(1)
		server.addGhosts(8)
		server.send("JoinQueue", racer, "Duel")
		server.advance(GhostConfig.WAIT_SECONDS - 1)
		server.send("LeaveQueue", racer)
		server.advance(0.5)
		server.send("JoinQueue", racer, "Duel")
		server.advance(1)
		assert(server.count(racer, "RaceSetup") == 0)
		server.send("LeaveQueue", racer)
		server.advance(60)
		assert(server.count(racer, "RaceSetup") == 0, "Partito fuori dalla coda")
	end,

	["Multiplayer: le ombre riempiono i posti vuoti, tutte di giocatori diversi"] = function()
		for playerCount = 1, RaceConfig.MULTIPLAYER_MAX_RACERS - 1 do
			local server = newServer()
			server.addGhosts(20)
			local players = joinGroup(server, 1, playerCount)
			local update = server.getLast(players[1], "QueueUpdate")
			assert(update[1] == playerCount and update[2], "Il conto non è partito")
			server.advance(RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS)
			local setups = server.getLast(players[1], "RaceSetup")[2]
			assert(#setups == RaceConfig.MULTIPLAYER_MAX_RACERS, `{#setups}`)
			local userIds, lanes = {}, {}
			for _, setup in setups do
				assert(not userIds[setup.userId] and not lanes[setup.lane])
				userIds[setup.userId], lanes[setup.lane] = true, true
			end
			local raceId, greenAt = startGroup(server, players)
			pressStart(server, players[1], raceId, greenAt, 0)
			server.advance(60)
			local results = server.getLast(players[1], "RaceResult")[2]
			assert(#results == RaceConfig.MULTIPLAYER_MAX_RACERS)
			for index = 2, #results do
				assert(results[index].distance <= results[index - 1].distance)
			end
			for _, result in results do
				if result.userId == 1 then
					assert((result.reward.distanceCoins > 0) == (result.place <= 3))
				end
			end
		end
	end,

	["con le ombre: se i giocatori escono tutti la gara finisce, e chi non parte può rigiocare"] = function()
		local server = newServer()
		server.addGhosts(20)
		local leaver, idle = server.join(1), server.join(2)
		server.send("JoinQueue", leaver, "Multiplayer")
		server.advance(RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS)
		assert(server.count(leaver, "RaceSetup") == 1)
		server.leave(leaver)
		server.send("JoinQueue", idle, "Duel")
		server.advance(60)
		assert(server.count(idle, "RaceResult") == 1)
		assert(idle.data.coins == 0 and idle.data.rankedRaces == 0)
		server.send("JoinQueue", idle, "Solo")
		assert(server.count(idle, "RaceSetup") == 2)
	end,

	["una corsa finita diventa un'ombra per gli altri, mai per chi è nello stesso server"] = function()
		local server = newServer()
		local owner, rival = server.join(1), server.join(2)
		startRace(server, owner)
		server.advance(60)
		local distance = server.getLast(owner, "RaceResult")[2][1].distance
		server.send("JoinQueue", rival, "Duel")
		server.advance(60)
		assert(server.count(rival, "RaceSetup") == 0, "Vede in gara chi è in lobby con lui")
		server.leave(owner)
		server.advance(60)
		assert(server.getLast(rival, "RaceSetup")[2][2].userId == 1)
		for _, result in server.getLast(rival, "RaceResult")[2] do
			assert(result.userId ~= 1 or result.distance == distance)
		end
		assert(owner.data.races == 1 and owner.data.wins == 0, "L'ombra ha cambiato i suoi dati")
	end,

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
		for _, mode in { "multiplayer", "solo", 1, {} } do
			server.send("JoinQueue", racer, mode)
		end
		server.send("JoinQueue", racer, nil)
		server.hasData = false
		server.send("JoinQueue", racer, "Solo")
		server.send("JoinQueue", racer, "Multiplayer")
		server.advance(60)
		assert(#server.messages[racer] == 0, "È partita una corsa")
	end,
	["gara tra amici: entrano solo gli invitati, e chi non è invitato non vede nulla"] = function()
		local server = newServer()
		local host, guest, stranger = server.join(1), server.join(2), server.join(3)
		assert(server.invoke("CreatePrivateRace", host, { 1 }) == nil, "non ci si invita da soli")
		local privateRaceId = server.invoke("CreatePrivateRace", host, { 2 })
		assert(privateRaceId ~= nil, "la gara non si è creata")
		assert(
			not server.invoke("JoinPrivateRace", stranger, privateRaceId),
			"un estraneo è entrato"
		)
		assert(not server.invoke("JoinPrivateRace", stranger, 0), "un estraneo è entrato senza id")
		assert(server.count(stranger, "PrivateRaceUpdate") == 0, "l'estraneo ha visto la gara")
		assert(server.invoke("JoinPrivateRace", guest, privateRaceId), "l'invitato non è entrato")
		assert(not server.invoke("JoinPrivateRace", guest, privateRaceId), "è entrato due volte")
		local names = server.getLast(host, "PrivateRaceUpdate")[2]
		assert(#names == 2, "l'elenco dei partecipanti non è completo")
	end,

	["gara tra amici: se chi l'ha creata esce, gli altri sono liberi di giocare"] = function()
		local server = newServer()
		local host, first, second = server.join(1), server.join(2), server.join(3)
		local privateRaceId = server.invoke("CreatePrivateRace", host, { 2, 3 })
		assert(server.invoke("JoinPrivateRace", first, privateRaceId))
		assert(server.invoke("JoinPrivateRace", second, privateRaceId))
		server.leave(host)
		assert(server.getLast(first, "PrivateRaceUpdate")[1] == nil, "la gara è ancora aperta")
		assert(server.getLast(second, "PrivateRaceUpdate")[1] == nil, "la gara è ancora aperta")
		assert(not server.invoke("StartPrivateRace", first, privateRaceId), "una gara chiusa parte")
		startDuel(server, first, second)
		assert(server.count(first, "RaceSetup") == 1, "non si può più giocare")
	end,

	["gara tra amici: la parte solo chi l'ha creata, con almeno due giocatori"] = function()
		local server = newServer()
		local host, guest = server.join(1), server.join(2)
		local privateRaceId = server.invoke("CreatePrivateRace", host, { 2 })
		assert(not server.invoke("StartPrivateRace", host, privateRaceId), "parte da soli")
		assert(server.invoke("JoinPrivateRace", guest, privateRaceId))
		assert(
			not server.invoke("StartPrivateRace", guest, privateRaceId),
			"la fa partire un invitato"
		)
		assert(server.invoke("StartPrivateRace", host, privateRaceId), "in due non parte")
		assert(server.getLast(host, "RaceSetup")[3] == "Duel", "in due non è un 1v1")
	end,

	["gara tra amici: il premio cala a ogni vittoria contro la stessa persona"] = function()
		local server = newServer()
		local host, guest = server.join(1), server.join(2)
		local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
		local previousCoins = nil
		for round = 1, 10 do
			local raceId, greenAt = startFriendDuel(server, host, guest)
			pressStart(server, guest, raceId, greenAt, 0.3)
			pressStart(server, host, raceId, greenAt, 0)
			local shiftSeconds = car.gearSeconds[1] - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
			shiftAt(server, host, raceId, greenAt, 1, shiftSeconds)
			server.advance(60)
			local results = server.getLast(host, "RaceResult")[2]
			assert(
				results[1].userId == 1 and results[1].place == 1,
				`round {round}: non ha vinto chi doveva`
			)
			assert(results[2].reward.distanceCoins == 0, `round {round}: chi perde ha preso monete`)
			local coins = results[1].reward.distanceCoins
			assert(coins > 0, `round {round}: la vittoria non paga`)
			if previousCoins then
				assert(
					coins < previousCoins,
					`round {round}: {coins} non è meno di {previousCoins}`
				)
			end
			previousCoins = coins
		end
	end,
}

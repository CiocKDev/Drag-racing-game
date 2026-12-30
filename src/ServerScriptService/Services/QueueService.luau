--!strict
-- Le code: riceve chi attraversa un arco o preme RIGIOCA e fa partire la sua gara. In Solo si parte
-- subito, nell'1v1 appena si è in due, nel Multiplayer dopo un conto alla rovescia o a gruppo pieno. Se
-- mancano giocatori veri, dopo una breve attesa i posti vuoti li riempiono le ombre.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local GhostConfig = require(ReplicatedStorage.Shared.GhostConfig)
local GhostService = require(script.Parent.GhostService)
local MessageLimiter = require(script.Parent.MessageLimiter)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceService = require(script.Parent.RaceService)
local Types = require(ReplicatedStorage.Shared.Types)

local Remotes = ReplicatedStorage.Remotes

local DUEL_RACER_COUNT = 2

-- La modalità chiesta per ultima, finché la gara non parte: chi cambia idea mentre i suoi dati si
-- caricano non deve trovarsi in coda lo stesso.
local requestedModes: { [Player]: string } = {}
-- Distingue ogni richiesta dalle precedenti dello stesso giocatore.
local requestNumbers: { [Player]: number } = {}
local lastRequestNumber = 0
-- In ordine di arrivo.
local duelQueue: { Player } = {}
local multiplayerQueue: { Player } = {}
-- Quando parte il gruppo Multiplayer; nil se si aspettano ancora giocatori.
local groupStartAt: number? = nil
-- Distingue il conto alla rovescia in corso da quelli annullati.
local countdownNumber = 0

local QueueService = {}

local function removeFrom(queue: { Player }, player: Player): boolean
	local place = table.find(queue, player)
	if place then
		table.remove(queue, place)
	end
	return place ~= nil
end

-- Fa partire i primi della coda, che devono bastare, con queste ombre.
local function startFirst(
	mode: Types.RaceMode,
	queue: { Player },
	racerCount: number,
	ghosts: { Types.GhostRun }?
)
	local racers = table.move(queue, 1, racerCount, 1, {})
	for _, player in racers do
		requestedModes[player] = nil
		removeFrom(queue, player)
	end
	RaceService.startRace(mode, racers, ghosts)
end

-- Toglie chi non può più correre, per esempio perché i suoi dati non sono più aperti qui: non deve
-- bloccare gli altri.
local function removeUnable(queue: { Player })
	for _, player in table.clone(queue) do
		if not RaceService.canRace(player) then
			requestedModes[player] = nil
			removeFrom(queue, player)
		end
	end
end

local function startDuels()
	removeUnable(duelQueue)
	while #duelQueue >= DUEL_RACER_COUNT do
		startFirst("Duel", duelQueue, DUEL_RACER_COUNT)
	end
end

-- Se nessuno arriva in tempo, l'avversario è un'ombra. Se non ce n'è una adatta si continua ad aspettare.
local function waitForDuel(player: Player, requestNumber: number)
	task.delay(GhostConfig.WAIT_SECONDS, function()
		if requestNumbers[player] ~= requestNumber or not table.find(duelQueue, player) then
			return
		end
		removeUnable(duelQueue)
		if not table.find(duelQueue, player) then
			return
		end
		local ghosts = GhostService.getGhosts({ player }, 1)
		if #ghosts == 1 then
			-- In coda c'è solo lui: con un altro la gara sarebbe già partita.
			startFirst("Duel", duelQueue, 1, ghosts)
		else
			waitForDuel(player, requestNumber)
		end
	end)
end

local function getGroupGhosts(): { Types.GhostRun }
	return GhostService.getGhosts(
		multiplayerQueue,
		RaceConfig.MULTIPLAYER_MAX_RACERS - #multiplayerQueue
	)
end

-- true se tra giocatori veri e ombre si può partire.
local function canStartGroup(): boolean
	return #multiplayerQueue >= RaceConfig.MULTIPLAYER_MIN_RACERS
		or #multiplayerQueue + #getGroupGhosts() >= RaceConfig.MULTIPLAYER_MIN_RACERS
end

local function cancelCountdown()
	countdownNumber += 1
	groupStartAt = nil
end

local updateMultiplayer: () -> ()

local function startCountdown()
	cancelCountdown()
	groupStartAt = workspace:GetServerTimeNow() + RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS
	local number = countdownNumber
	task.delay(RaceConfig.MULTIPLAYER_COUNTDOWN_SECONDS, function()
		if number ~= countdownNumber then
			return
		end
		cancelCountdown()
		removeUnable(multiplayerQueue)
		local ghosts = getGroupGhosts()
		if #multiplayerQueue + #ghosts >= RaceConfig.MULTIPLAYER_MIN_RACERS then
			startFirst("Multiplayer", multiplayerQueue, #multiplayerQueue, ghosts)
		end
		updateMultiplayer()
	end)
end

-- Le ombre adatte possono arrivare più tardi: finché il conto non parte si ricontrolla.
local function retryLater()
	local number = countdownNumber
	task.delay(GhostConfig.WAIT_SECONDS, function()
		if number == countdownNumber then
			updateMultiplayer()
		end
	end)
end

-- Va chiamata ogni volta che la coda cambia: avvia o annulla il conto e lo dice a chi aspetta.
function updateMultiplayer()
	removeUnable(multiplayerQueue)
	if #multiplayerQueue >= RaceConfig.MULTIPLAYER_MAX_RACERS then
		cancelCountdown()
		startFirst("Multiplayer", multiplayerQueue, RaceConfig.MULTIPLAYER_MAX_RACERS)
	end
	if #multiplayerQueue == 0 then
		cancelCountdown()
	elseif not canStartGroup() then
		cancelCountdown()
		retryLater()
	elseif not groupStartAt then
		startCountdown()
	end
	for _, player in multiplayerQueue do
		Remotes.QueueUpdate:FireClient(player, #multiplayerQueue, groupStartAt)
	end
end

local function leaveQueue(player: Player)
	requestedModes[player] = nil
	requestNumbers[player] = nil
	removeFrom(duelQueue, player)
	if removeFrom(multiplayerQueue, player) then
		updateMultiplayer()
	end
end

local function onJoinQueue(player: Player, mode: unknown)
	if
		not MessageLimiter.canSend(player)
		or (mode ~= "Solo" and mode ~= "Duel" and mode ~= "Multiplayer")
	then
		return
	end
	if requestedModes[player] == mode then
		return
	end
	-- Si aspetta una gara sola per volta.
	leaveQueue(player)
	requestedModes[player] = mode
	local hasData = DataService.waitForData(player)
	if requestedModes[player] ~= mode then
		return
	end
	if not hasData or not RaceService.canRace(player) then
		leaveQueue(player)
	elseif mode == "Solo" then
		leaveQueue(player)
		RaceService.startRace("Solo", { player })
	elseif mode == "Duel" and not table.find(duelQueue, player) then
		table.insert(duelQueue, player)
		startDuels()
		lastRequestNumber += 1
		requestNumbers[player] = lastRequestNumber
		waitForDuel(player, lastRequestNumber)
	elseif mode == "Multiplayer" and not table.find(multiplayerQueue, player) then
		table.insert(multiplayerQueue, player)
		updateMultiplayer()
	end
end

local function onLeaveQueue(player: Player)
	if MessageLimiter.canSend(player) then
		leaveQueue(player)
	end
end

function QueueService.init()
	Remotes.JoinQueue.OnServerEvent:Connect(onJoinQueue)
	Remotes.LeaveQueue.OnServerEvent:Connect(onLeaveQueue)
	Players.PlayerRemoving:Connect(leaveQueue)
end

return QueueService

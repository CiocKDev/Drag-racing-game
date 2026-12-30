--!strict
-- Le code: riceve chi attraversa un arco o preme RIGIOCA e fa partire la sua gara. In Solo si parte
-- subito, nell'1v1 appena si è in due, nel Multiplayer dopo un conto alla rovescia o a gruppo pieno.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local MessageLimiter = require(script.Parent.MessageLimiter)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceService = require(script.Parent.RaceService)
local Types = require(ReplicatedStorage.Shared.Types)

local Remotes = ReplicatedStorage.Remotes

local DUEL_RACER_COUNT = 2

-- La modalità chiesta per ultima, finché la gara non parte: chi cambia idea mentre i suoi dati si
-- caricano non deve trovarsi in coda lo stesso.
local requestedModes: { [Player]: string } = {}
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

-- Fa partire i primi della coda, che devono bastare.
local function startFirst(mode: Types.RaceMode, queue: { Player }, racerCount: number)
	local racers = table.move(queue, 1, racerCount, 1, {})
	for _, player in racers do
		requestedModes[player] = nil
		removeFrom(queue, player)
	end
	RaceService.startRace(mode, racers)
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
		if #multiplayerQueue >= RaceConfig.MULTIPLAYER_MIN_RACERS then
			startFirst("Multiplayer", multiplayerQueue, #multiplayerQueue)
		end
		updateMultiplayer()
	end)
end

-- Va chiamata ogni volta che la coda cambia: avvia o annulla il conto e lo dice a chi aspetta.
function updateMultiplayer()
	removeUnable(multiplayerQueue)
	if #multiplayerQueue >= RaceConfig.MULTIPLAYER_MAX_RACERS then
		cancelCountdown()
		startFirst("Multiplayer", multiplayerQueue, RaceConfig.MULTIPLAYER_MAX_RACERS)
	end
	if #multiplayerQueue < RaceConfig.MULTIPLAYER_MIN_RACERS then
		cancelCountdown()
	elseif not groupStartAt then
		startCountdown()
	end
	for _, player in multiplayerQueue do
		Remotes.QueueUpdate:FireClient(player, #multiplayerQueue, groupStartAt)
	end
end

local function leaveQueue(player: Player)
	requestedModes[player] = nil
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

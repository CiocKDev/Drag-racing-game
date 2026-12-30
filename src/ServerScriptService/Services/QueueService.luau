--!strict
-- Le code: riceve chi attraversa un arco o preme RIGIOCA e fa partire la sua gara. In Solo si parte
-- subito, nell'1v1 appena si è in due. Il Multiplayer è ancora chiuso e le sue richieste non fanno nulla.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local MessageLimiter = require(script.Parent.MessageLimiter)
local RaceService = require(script.Parent.RaceService)

local Remotes = ReplicatedStorage.Remotes

local DUEL_RACER_COUNT = 2

-- La modalità chiesta per ultima, finché la gara non parte: chi cambia idea mentre i suoi dati si
-- caricano non deve trovarsi in coda lo stesso.
local requestedModes: { [Player]: string } = {}
-- In ordine di arrivo.
local duelQueue: { Player } = {}

local QueueService = {}

local function leaveQueue(player: Player)
	requestedModes[player] = nil
	local place = table.find(duelQueue, player)
	if place then
		table.remove(duelQueue, place)
	end
end

local function startDuels()
	while #duelQueue >= DUEL_RACER_COUNT do
		local racers: { Player } = {}
		for _, player in table.clone(duelQueue) do
			if not RaceService.canRace(player) then
				-- I suoi dati non sono più aperti qui: non deve bloccare gli altri.
				leaveQueue(player)
			elseif #racers < DUEL_RACER_COUNT then
				table.insert(racers, player)
			end
		end
		if #racers < DUEL_RACER_COUNT then
			return
		end
		for _, player in racers do
			leaveQueue(player)
		end
		RaceService.startRace("Duel", racers)
	end
end

local function onJoinQueue(player: Player, mode: unknown)
	if not MessageLimiter.canSend(player) or (mode ~= "Solo" and mode ~= "Duel") then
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
	elseif not table.find(duelQueue, player) then
		table.insert(duelQueue, player)
		startDuels()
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

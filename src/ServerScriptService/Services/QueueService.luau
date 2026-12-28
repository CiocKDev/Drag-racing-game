--!strict
-- Le code: riceve chi attraversa un arco o preme RIGIOCA e fa partire la sua gara. In Solo si parte
-- subito; 1v1 e Multiplayer sono ancora chiusi e le loro richieste non fanno nulla.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local MessageLimiter = require(script.Parent.MessageLimiter)
local RaceService = require(script.Parent.RaceService)

local Remotes = ReplicatedStorage.Remotes

local QueueService = {}

local function onJoinQueue(player: Player, mode: unknown)
	if not MessageLimiter.canSend(player) or mode ~= "Solo" then
		return
	end
	-- Mentre si aspetta può arrivare un'altra richiesta: chi è già in gara lo controlla RaceService.
	if DataService.waitForData(player) then
		RaceService.startSolo(player)
	end
end

function QueueService.init()
	Remotes.JoinQueue.OnServerEvent:Connect(onJoinQueue)
end

return QueueService

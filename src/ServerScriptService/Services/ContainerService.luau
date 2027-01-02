--!strict
-- I container: controlla, fa pagare, estrae l'auto e la salva in un colpo solo. Dal client arriva solo
-- l'id del container.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ContainerConfig = require(ReplicatedStorage.Shared.ContainerConfig)
local DataService = require(script.Parent.DataService)
local MessageLimiter = require(script.Parent.MessageLimiter)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Types = require(ReplicatedStorage.Shared.Types)

local Remotes = ReplicatedStorage.Remotes

local UNAVAILABLE: Types.ContainerResult = { result = "Unavailable" }

local random = Random.new()
-- Quando ognuno ha aperto l'ultimo container, da os.clock().
local lastOpenedAt: { [Player]: number } = {}

local ContainerService = {}

local function openContainer(player: Player, containerId: unknown): Types.ContainerResult
	if not MessageLimiter.canSend(player) or type(containerId) ~= "string" then
		return UNAVAILABLE
	end
	-- Si possono aprire due container uguali di fila, quindi il possesso non ferma una richiesta doppia
	-- come succede per le auto del garage: la ferma il tempo.
	local now = os.clock()
	local openedAt = lastOpenedAt[player]
	if openedAt and now - openedAt < ContainerConfig.MIN_SECONDS_BETWEEN_OPENINGS then
		return UNAVAILABLE
	end
	local answer = DataService.changeData(
		player,
		function(data: Types.PlayerData): Types.ContainerResult
			return PlayerData.openContainer(data, containerId, random:NextNumber())
		end
	)
	if not answer then
		return UNAVAILABLE
	end
	if answer.result == "Done" then
		lastOpenedAt[player] = now
	end
	return answer
end

function ContainerService.init()
	Remotes.OpenContainer.OnServerInvoke = openContainer
	Players.PlayerRemoving:Connect(function(player: Player)
		lastOpenedAt[player] = nil
	end)
end

return ContainerService

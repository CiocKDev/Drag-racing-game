--!strict
-- Conta i messaggi di ogni giocatore, di qualsiasi remote: chi ne manda troppi viene ignorato fino al
-- secondo successivo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)

type MessageWindow = {
	startedAt: number,
	count: number,
}

local messageWindows: { [Player]: MessageWindow } = {}

local MessageLimiter = {}

function MessageLimiter.canSend(player: Player): boolean
	local now = os.clock()
	local window = messageWindows[player]
	if not window or now - window.startedAt >= 1 then
		window = { startedAt = now, count = 0 }
		messageWindows[player] = window
	end
	window.count += 1
	return window.count <= RaceConfig.MAX_MESSAGES_PER_SECOND
end

function MessageLimiter.init()
	Players.PlayerRemoving:Connect(function(player: Player)
		messageWindows[player] = nil
	end)
end

return MessageLimiter

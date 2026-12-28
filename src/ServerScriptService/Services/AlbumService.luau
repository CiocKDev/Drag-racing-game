--!strict
-- L'Album: a fine corsa estrae il souvenir della zona raggiunta e lo registra nei dati salvati, con la
-- vernice che sblocca. Controlla anche la scelta della vernice: dal client arriva solo il suo id.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local MessageLimiter = require(script.Parent.MessageLimiter)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local Remotes = ReplicatedStorage.Remotes

local random = Random.new()

local AlbumService = {}

-- hitShare è la quota di cambi azzeccati, da 0 a 1. nil se i dati non si possono salvare.
function AlbumService.giveSouvenir(
	player: Player,
	car: Types.CarData,
	distance: number,
	hitShare: number
): Types.SouvenirDrop?
	local souvenirId = SouvenirConfig.pickSouvenir(distance, random:NextNumber()).id
	local version = SouvenirConfig.pickVersion(hitShare, random:NextNumber())
	return DataService.changeData(player, function(data: Types.PlayerData): Types.SouvenirDrop
		return PlayerData.addSouvenir(data, souvenirId, version, car)
	end)
end

function AlbumService.init()
	Remotes.SelectPaint.OnServerInvoke = function(
		player: Player,
		paintId: unknown
	): Types.ShopResult
		if not MessageLimiter.canSend(player) or type(paintId) ~= "string" then
			return "Unavailable"
		end
		return DataService.changeData(player, function(data: Types.PlayerData): Types.ShopResult
			return PlayerData.selectPaint(data, paintId)
		end) or "Unavailable"
	end
end

return AlbumService

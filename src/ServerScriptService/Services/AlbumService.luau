--!strict
-- L'Album: a fine corsa estrae il souvenir della zona raggiunta e lo registra nei dati salvati.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local Types = require(ReplicatedStorage.Shared.Types)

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

return AlbumService

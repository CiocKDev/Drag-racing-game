--!strict
-- Il garage: compra, sceglie e potenzia le auto. Prezzo e possesso si controllano qui, sui dati salvati;
-- dal client arrivano solo l'id dell'auto e della statistica.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local MessageLimiter = require(script.Parent.MessageLimiter)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Types = require(ReplicatedStorage.Shared.Types)

local Remotes = ReplicatedStorage.Remotes

type ShopAction = (data: Types.PlayerData) -> Types.ShopResult

local ShopService = {}

local function handleRequest(player: Player, action: ShopAction): Types.ShopResult
	if not MessageLimiter.canSend(player) then
		return "Unavailable"
	end
	return DataService.changeData(player, action) or "Unavailable"
end

function ShopService.init()
	Remotes.BuyCar.OnServerInvoke = function(player: Player, carId: unknown): Types.ShopResult
		return handleRequest(player, function(data: Types.PlayerData): Types.ShopResult
			return if type(carId) == "string" then PlayerData.buyCar(data, carId) else "Unavailable"
		end)
	end
	Remotes.SelectCar.OnServerInvoke = function(player: Player, carId: unknown): Types.ShopResult
		return handleRequest(player, function(data: Types.PlayerData): Types.ShopResult
			return if type(carId) == "string"
				then PlayerData.selectCar(data, carId)
				else "Unavailable"
		end)
	end
	Remotes.BuyUpgrade.OnServerInvoke = function(
		player: Player,
		carId: unknown,
		statId: unknown
	): Types.ShopResult
		return handleRequest(player, function(data: Types.PlayerData): Types.ShopResult
			return if type(carId) == "string" and type(statId) == "string"
				then PlayerData.buyUpgrade(data, carId, statId)
				else "Unavailable"
		end)
	end
end

return ShopService

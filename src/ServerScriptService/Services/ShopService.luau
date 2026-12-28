--!strict
-- Il garage: compra e sceglie le auto. Prezzo e possesso si controllano qui, sui dati salvati; dal
-- client arriva solo l'id dell'auto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local MessageLimiter = require(script.Parent.MessageLimiter)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Types = require(ReplicatedStorage.Shared.Types)

local Remotes = ReplicatedStorage.Remotes

type ShopAction = (data: Types.PlayerData, carId: string) -> Types.ShopResult

local ShopService = {}

local function handleRequest(player: Player, carId: unknown, action: ShopAction): Types.ShopResult
	if not MessageLimiter.canSend(player) or type(carId) ~= "string" then
		return "Unavailable"
	end
	local result = DataService.changeData(player, function(data: Types.PlayerData): Types.ShopResult
		return action(data, carId)
	end)
	return result or "Unavailable"
end

function ShopService.init()
	Remotes.BuyCar.OnServerInvoke = function(player: Player, carId: unknown): Types.ShopResult
		return handleRequest(player, carId, PlayerData.buyCar)
	end
	Remotes.SelectCar.OnServerInvoke = function(player: Player, carId: unknown): Types.ShopResult
		return handleRequest(player, carId, PlayerData.selectCar)
	end
end

return ShopService

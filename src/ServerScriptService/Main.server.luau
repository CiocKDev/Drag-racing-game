--!strict
-- Avvio del server. Non serve modificarlo: un nuovo Service in Services parte da solo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Loader = require(ReplicatedStorage.Shared.Loader)

Loader.run(ServerScriptService.Services)

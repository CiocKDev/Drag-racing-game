-- Prova le ombre salvate: GhostService vero, in server finti che condividono un DataStore finto.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local GhostConfig = require("../src/ReplicatedStorage/Shared/GhostConfig")
local GhostRun = require("../src/ReplicatedStorage/Shared/GhostRun")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")
local UpgradeConfig = require("../src/ReplicatedStorage/Shared/UpgradeConfig")

local SOURCE = fs.readFile("src/ServerScriptService/Services/GhostService.luau")

-- saved contiene testo: come nel vero DataStore, passa solo ciò che si può scrivere in JSON.
local function newCloud()
	local cloud = { saved = {}, userIds = {}, isBroken = false }
	cloud.store = {
		GetAsync = function(_, key)
			assert(not cloud.isBroken, "502")
			return if cloud.saved[key] then serde.decode("json", cloud.saved[key]) else nil
		end,
		UpdateAsync = function(self, key, transform)
			local value, userIds = transform(self:GetAsync(key))
			cloud.saved[key], cloud.userIds[key] = serde.encode("json", value), userIds
			return self:GetAsync(key)
		end,
	}
	return cloud
end

local function newServer(cloud, isStudio: boolean)
	local server = { warnings = 0 }
	local loop = nil
	local services = {
		DataStoreService = {
			GetDataStore = function()
				assert(not isStudio, "In Studio non si tocca il DataStore")
				return cloud.store
			end,
		},
		Players = {
			GetPlayers = function()
				return {}
			end,
		},
		RunService = {
			IsStudio = function()
				return isStudio
			end,
		},
		ReplicatedStorage = {
			Shared = {
				CarConfig = CarConfig,
				GhostConfig = GhostConfig,
				GhostRun = GhostRun,
				PlayerData = PlayerData,
				Types = {},
				UpgradeConfig = UpgradeConfig,
			},
		},
	}
	local environment = {
		game = {
			GetService = function(_, name)
				return services[name]
			end,
			BindToClose = function(_, callback)
				server.close = callback
			end,
		},
		script = {
			Parent = {
				DataService = {
					getData = function(player)
						return player.data
					end,
				},
			},
		},
		Random = {
			new = function()
				return {
					NextNumber = function()
						return math.random()
					end,
					NextInteger = function(_, minimum)
						return minimum
					end,
				}
			end,
		},
		task = {
			spawn = function(callback)
				callback()
			end,
			wait = function()
				coroutine.yield()
			end,
		},
		warn = function()
			server.warnings += 1
		end,
		require = function(module)
			return module
		end,
	}
	local service = luau.load(SOURCE, { debugName = "GhostService", environment = environment })()
	loop = coroutine.create(service.start)
	server.service = service
	-- Un giro di sincronizzazione.
	function server.sync()
		local ok, message = coroutine.resume(loop)
		assert(ok, message)
	end
	server.sync()
	return server
end

local function newGhost(userId: number)
	while true do
		local ghost = GhostRun.simulate(userId, `Pilota{userId}`, "Rusty", 0.1, math.random)
		if ghost then
			ghost.recordedAt = os.time()
			ghost.upgrades = { StartSpeed = 0 }
			return ghost
		end
	end
end

-- Quante ombre diverse vede un giocatore con forza media.
local function countGhosts(server): number
	local data = PlayerData.new()
	data.rankedRaces, data.averageShare = 10, 0.5
	return #server.service.getGhosts({ { UserId = 99, data = data } }, 4)
end

return {
	["le corse di un server arrivano agli altri, insieme a quelle già salvate"] = function()
		local cloud = newCloud()
		local first, second = newServer(cloud, false), newServer(cloud, false)
		first.service.addRun(newGhost(1))
		second.service.addRun(newGhost(2))
		first.sync()
		second.sync()
		assert(countGhosts(newServer(cloud, false)) >= 1)
		local saved = serde.decode("json", cloud.saved.Rusty_1)
		assert(#saved == 2, "Un server ha cancellato le corse dell'altro")
		assert(#cloud.userIds.Rusty_1 == 2)
		for _, ghost in saved do
			assert(GhostRun.isValid(ghost, os.time()), "Salvata e riletta non torna più")
		end
	end,

	["se il salvataggio fallisce si riprova, e alla chiusura non si perde nulla"] = function()
		local cloud = newCloud()
		local server = newServer(cloud, false)
		cloud.isBroken = true
		server.service.addRun(newGhost(1))
		server.sync()
		assert(server.warnings > 0 and cloud.saved.Rusty_1 == nil)
		cloud.isBroken = false
		server.close()
		assert(#serde.decode("json", cloud.saved.Rusty_1) == 1)
	end,

	["in Studio ci sono ombre inventate, per ogni auto"] = function()
		local server = newServer(newCloud(), true)
		for _, car in CarConfig.CAR_LIST do
			local data = PlayerData.new()
			data.ownedCars, data.selectedCar = { car.id }, car.id
			for _, streak in { -3, 0, 3 } do
				data.rankedRaces, data.rankedStreak = 10, streak
				local ghosts = server.service.getGhosts({ { UserId = 99, data = data } }, 4)
				assert(#ghosts >= 2, `{car.id}, serie {streak}: {#ghosts}`)
			end
		end
	end,
}

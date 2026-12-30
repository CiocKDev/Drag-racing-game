--!strict
-- Le ombre: registra le corse finite e le dà a chi corre contro altri quando mancano giocatori veri.
-- Le corse sono condivise tra tutti i server con un DataStore.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local DataService = require(script.Parent.DataService)
local GhostConfig = require(ReplicatedStorage.Shared.GhostConfig)
local GhostRun = require(ReplicatedStorage.Shared.GhostRun)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)

-- Va cambiato se cambia la forma di Types.GhostRun: le corse vecchie non si leggerebbero più.
local STORE_NAME = "GhostRuns1"
-- Ombre inventate per provare in Studio, dove quelle vere non ci sono.
local STUDIO_GHOSTS_PER_CAR = 12
local STUDIO_MAX_ERRORS = { 0.05, 0.1, 0.2, 0.35 }

local random = Random.new()
local shard = random:NextInteger(1, GhostConfig.SHARD_COUNT)
-- Per id dell'auto: le corse che si possono usare, e quelle di questo server ancora da salvare.
local pool: { [string]: { Types.GhostRun } } = {}
local pending: { [string]: { Types.GhostRun } } = {}

local GhostService = {}

local function getRandom(): number
	return random:NextNumber()
end

-- Registra una corsa finita; quelle che non possono diventare ombre si ignorano.
function GhostService.addRun(ghost: Types.GhostRun)
	if not GhostRun.canRecord(ghost.luckResult) then
		return
	end
	local carId, now = ghost.carId, os.time()
	pool[carId] = GhostRun.merge(pool[carId] or {}, { ghost }, now)
	pending[carId] = GhostRun.merge(pending[carId] or {}, { ghost }, now)
end

-- Fino a count ombre della forza giusta per questi giocatori. Mai di chi è in questo server: lo si
-- vedrebbe in due posti insieme.
function GhostService.getGhosts(players: { Player }, count: number): { Types.GhostRun }
	local targets = {}
	for _, player in players do
		local data = DataService.getData(player)
		if data then
			local car = PlayerData.getSelectedCar(data)
			local upgrades = PlayerData.getUpgrades(data, car.id)
			table.insert(
				targets,
				GhostRun.getTarget(data, UpgradeConfig.getUpgradedCar(car, upgrades))
			)
		end
	end
	if #targets == 0 or count <= 0 then
		return {}
	end
	local presentIds: { [number]: boolean } = {}
	for _, player in Players:GetPlayers() do
		presentIds[player.UserId] = true
	end
	local ghosts = {}
	for _, carGhosts in pool do
		for _, ghost in carGhosts do
			if not presentIds[ghost.userId] then
				table.insert(ghosts, ghost)
			end
		end
	end
	return GhostRun.pick(ghosts, GhostRun.getAverageTarget(targets), count, getRandom)
end

-- Quelle salvate prima di un aggiornamento del gioco possono non valere più.
local function getValid(ghosts: { Types.GhostRun }): { Types.GhostRun }
	local valid = {}
	for _, ghost in ghosts do
		if GhostRun.isValid(ghost, os.time()) then
			table.insert(valid, ghost)
		end
	end
	return valid
end

-- Manda le corse nuove di un'auto e riceve quelle degli altri server.
local function syncCar(store: DataStore, carId: string)
	local key = `{carId}_{shard}`
	local sent = pending[carId]
	pending[carId] = nil
	local ok, result = pcall(function(): any -- any: i dati salvati non hanno tipo
		if not sent then
			return (store:GetAsync(key))
		end
		return (
			store:UpdateAsync(key, function(saved: any)
				local merged = GhostRun.merge(saved or {}, sent, os.time())
				local userIds = {}
				for _, ghost in merged do
					table.insert(userIds, ghost.userId)
				end
				-- Roblox così sa di chi sono i dati, se un giocatore chiede di cancellarli.
				return merged, userIds
			end)
		)
	end)
	if ok then
		pool[carId] = GhostRun.merge(pool[carId] or {}, getValid(result or {}), os.time())
		return
	end
	warn(`Ombre di {carId} non sincronizzate: {result}`)
	if sent then
		-- Si riprova al prossimo giro.
		pending[carId] = GhostRun.merge(pending[carId] or {}, sent, os.time())
	end
end

local function savePending(store: DataStore)
	local remaining = 0
	for carId in table.clone(pending) do
		remaining += 1
		task.spawn(function()
			syncCar(store, carId)
			remaining -= 1
		end)
	end
	while remaining > 0 do
		task.wait()
	end
end

local function addStudioGhosts()
	for carIndex, car in CarConfig.CAR_LIST do
		for index = 1, STUDIO_GHOSTS_PER_CAR do
			local maxError = STUDIO_MAX_ERRORS[(index - 1) % #STUDIO_MAX_ERRORS + 1]
			local id = carIndex * 100 + index
			-- Gli id negativi non sono di nessuno.
			local ghost = GhostRun.simulate(-1000 - id, `Prova{id}`, car.id, maxError, getRandom)
			if ghost then
				ghost.recordedAt = os.time()
				pool[car.id] = GhostRun.merge(pool[car.id] or {}, { ghost }, os.time())
			end
		end
	end
end

function GhostService.start()
	if RunService:IsStudio() then
		-- Le prove non devono finire tra le corse dei giocatori veri.
		addStudioGhosts()
		return
	end
	local store = DataStoreService:GetDataStore(STORE_NAME)
	game:BindToClose(function()
		savePending(store)
	end)
	while true do
		for _, car in CarConfig.CAR_LIST do
			syncCar(store, car.id)
		end
		task.wait(GhostConfig.SYNC_SECONDS)
	end
end

return GhostService

-- Controlla le ombre: corse registrate, forza cercata, scelta ed elenchi.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local GhostConfig = require("../src/ReplicatedStorage/Shared/GhostConfig")
local GhostRun = require("../src/ReplicatedStorage/Shared/GhostRun")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")

local ERRORS = { 0.05, 0.1, 0.2, 0.35 }

local random = Random and Random.new(3)
local function getRandom(): number
	return if random then random:NextNumber() else math.random()
end

-- Corse di giocatori tutti diversi, con ogni auto e bravura.
local function newGhosts(perCar: number)
	local ghosts = {}
	for _, car in CarConfig.CAR_LIST do
		for index = 1, perCar do
			local ghost = GhostRun.simulate(
				#ghosts + 1,
				"Prova",
				car.id,
				ERRORS[(index - 1) % #ERRORS + 1],
				getRandom
			)
			if ghost then
				table.insert(ghosts, ghost)
			end
		end
	end
	return ghosts
end

local GHOSTS = newGhosts(40)

local function newPlayer(streak: number)
	local data = PlayerData.new()
	data.rankedRaces, data.rankedStreak, data.averageShare = 20, streak, 0.6
	return data
end

return {
	["ogni corsa registrata, rifatta, porta agli stessi metri"] = function()
		assert(#GHOSTS > #CarConfig.CAR_LIST * 25, `solo {#GHOSTS} corse`)
		for _, ghost in GHOSTS do
			assert(GhostRun.isValid(ghost, 0), `{ghost.carId}: {ghost.luckResult.distance} m`)
			assert(GhostRun.getFinishSeconds(ghost) >= ghost.luckSeconds)
		end
	end,

	["si scartano corse vecchie, di auto tolte o che non tornano più"] = function()
		local now = (GhostConfig.MAX_AGE_DAYS + 1) * 86400
		assert(not GhostRun.isValid(GHOSTS[1], now))
		for _, change in
			{
				{ carId = "AutoTolta" },
				{ luckResult = { eventId = "NoEvent", rarity = 50, distance = 123456 } },
				{ luckResult = { eventId = "EventoTolto", rarity = 50, distance = 100 } },
			}
		do
			local ghost = table.clone(GHOSTS[1])
			for key, value in change do
				ghost[key] = value
			end
			assert(not GhostRun.isValid(ghost, 0))
		end
	end,

	["gli eventi rari non diventano ombre"] = function()
		assert(not GhostRun.canRecord({ eventId = "WorldEnd", rarity = 1e12, distance = 60000 }))
		assert(not GhostRun.canRecord({ eventId = "NoEvent", rarity = 2, distance = 0 }))
		assert(GhostRun.canRecord({ eventId = "Tailwind", rarity = 1e6, distance = 900 }))
	end,

	["più si perde più gli avversari sono deboli, più si vince più sono forti"] = function()
		local previous = 0
		for streak = -5, 5 do
			local factor = GhostRun.getFactor(newPlayer(streak))
			assert(factor >= previous and factor > 0)
			previous = factor
		end
		assert(GhostRun.getFactor(newPlayer(-1)) < 1 and GhostRun.getFactor(newPlayer(1)) > 1)
		local newcomer = PlayerData.new()
		assert(GhostRun.getFactor(newcomer) == GhostConfig.NEWCOMER_FACTOR)
		assert(#GhostConfig.GROUP_SPREAD >= 4)
	end,

	["chi perde trova auto e corse peggiori di chi vince"] = function()
		local car = CarConfig.CAR_LIST[math.ceil(#CarConfig.CAR_LIST / 2)]
		local averages = {}
		for _, streak in { -3, 3 } do
			local target = GhostRun.getTarget(newPlayer(streak), car)
			local distance, potential = 0, 0
			for _ = 1, 100 do
				local ghost = GhostRun.pick(GHOSTS, target, 1, getRandom)[1]
				distance += ghost.luckResult.distance / 100
				potential += GhostRun.getCar(ghost).potential / 100
			end
			averages[streak] = { distance = distance, potential = potential }
		end
		assert(averages[-3].distance * 1.5 < averages[3].distance)
		assert(averages[-3].potential < averages[3].potential)
	end,

	["si scelgono giocatori diversi, e nessuno se sono tutti troppo lontani"] = function()
		local target = { distance = 500, potential = 900 }
		local owners = {}
		for _, ghost in GhostRun.pick(GHOSTS, target, 4, getRandom) do
			assert(not owners[ghost.userId])
			owners[ghost.userId] = true
		end
		assert(#GhostRun.pick(GHOSTS, target, 4, getRandom) == 4)
		assert(#GhostRun.pick(GHOSTS, { distance = 1e9, potential = 900 }, 1, getRandom) == 0)
		assert(#GhostRun.pick({}, target, 4, getRandom) == 0)
	end,

	["di ogni giocatore resta la corsa più recente, fino al numero massimo"] = function()
		local old, new = table.clone(GHOSTS[1]), table.clone(GHOSTS[2])
		old.userId, new.userId = 1, 1
		old.recordedAt, new.recordedAt = 10, 20
		local merged = GhostRun.merge({ old }, { new }, 30)
		assert(#merged == 1 and merged[1] == new)
		assert(#GhostRun.merge(GHOSTS, {}, 0) == GhostConfig.RUNS_PER_CAR)
	end,
}

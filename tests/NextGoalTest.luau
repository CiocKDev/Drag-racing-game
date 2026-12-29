-- Controlla la scoperta delle zone, la mappa e il traguardo mostrato a fine corsa.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local NextGoal = require("../src/ReplicatedStorage/Shared/NextGoal")
local PlayerData = require("../src/ReplicatedStorage/Shared/PlayerData")
local RewardConfig = require("../src/ReplicatedStorage/Shared/RewardConfig")
local SouvenirConfig = require("../src/ReplicatedStorage/Shared/SouvenirConfig")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local ZONE_2 = ZoneConfig.getZoneStart(2)
local ZONE_4 = ZoneConfig.getZoneStart(4)
local ZONE_5 = ZoneConfig.getZoneStart(5)
local NO_COINS = { distanceCoins = 0, eventCoins = 0, recordCoins = 0, zoneCoins = 0 }

local function addAllCars(data)
	data.ownedCars = {}
	for _, car in CarConfig.CAR_LIST do
		table.insert(data.ownedCars, car.id)
	end
end

local function addAllSouvenirs(data)
	for _, souvenirs in SouvenirConfig.SOUVENIRS do
		for _, souvenir in souvenirs do
			data.souvenirs[souvenir.id] = { "Normal" }
		end
	end
end

local function finishRace(data, eventId: string, distance: number, distanceCoins: number)
	PlayerData.addRace(data, NO_COINS, eventId, distance)
	return NextGoal.getNextGoal(data, eventId, distance, distanceCoins)
end

-- Il traguardo dev'essere vero e non ancora raggiunto.
local function checkGoal(data, goal, eventId: string, distance: number, distanceCoins: number)
	if goal.kind == "Zone" then
		local isRare = eventId == "MegaNitro"
		assert(goal.isFromRecord == isRare)
		local from = if isRare then data.bestDistance else distance
		local reached = ZoneConfig.getZoneIndexAt(from + goal.meters)
		-- Il nome compare solo se la zona è già stata vista con un evento raro.
		local isHidden = PlayerData.getZoneState(data, reached) == "Hidden"
		local zoneId = ZoneConfig.ZONES[reached].id
		assert(goal.zoneId == (if isHidden then nil else zoneId) and goal.meters > 0)
		local isNamed =
			string.find(Texts.formatGoal(goal), Texts.ZONE_DESTINATIONS[zoneId], 1, true)
		assert((isNamed == nil) == isHidden, "Nome di una zona mai vista")
		assert(ZoneConfig.getZoneIndexAt(from + goal.meters - 1) < reached, "Metri di troppo")
		assert(not table.find(data.zonesDiscovered, reached), "Zona già scoperta")
	elseif goal.kind == "Record" then
		assert(eventId ~= "MegaNitro")
		assert(distance + goal.meters > data.bestDistance)
		assert(distance + goal.meters - 1 <= data.bestDistance)
	elseif goal.kind == "Car" then
		local price = CarConfig.CARS[goal.carId].price
		assert(not PlayerData.ownsCar(data, goal.carId))
		assert(goal.missingCoins == price - data.coins and goal.missingCoins > 0)
		if goal.races then
			assert(data.coins + goal.races * distanceCoins >= price)
			assert(data.coins + (goal.races - 1) * distanceCoins < price)
		end
	else
		local found = SouvenirConfig.countFound(goal.zoneId, data.souvenirs)
		local total = #SouvenirConfig.SOUVENIRS[goal.zoneId]
		assert(goal.missingCount == total - found and goal.missingCount > 0)
	end
	assert(#Texts.formatGoal(goal) > 0)
end

return {
	["una corsa normale scopre anche le zone attraversate, una volta sola"] = function()
		local data = PlayerData.new()
		local distance = ZONE_4 + 50
		local zones = PlayerData.getNewZones(data, "NoEvent", distance)
		assert(table.concat(zones, " ") == "2 3 4")
		PlayerData.addRace(data, NO_COINS, "NoEvent", distance)
		assert(table.concat(data.zonesDiscovered, " ") == "1 2 3 4")
		assert(#PlayerData.getNewZones(data, "NoEvent", distance) == 0)
		PlayerData.addRace(data, NO_COINS, "NoEvent", distance)
		assert(#data.zonesDiscovered == 4)
	end,

	["una zona si scopre esattamente al suo inizio"] = function()
		local data = PlayerData.new()
		local zoneStart = ZoneConfig.getZoneStart(2)
		assert(#PlayerData.getNewZones(data, "NoEvent", zoneStart - 0.01) == 0)
		assert(#PlayerData.getNewZones(data, "NoEvent", zoneStart) == 1)
	end,

	["un evento raro mostra le zone ma il premio resta da conquistare"] = function()
		local data = PlayerData.new()
		assert(PlayerData.getZoneState(data, 1) == "Discovered")
		assert(PlayerData.getZoneState(data, 2) == "Hidden")
		PlayerData.addRace(data, NO_COINS, "WorldEnd", ZoneConfig.ROAD_LENGTH)
		assert(#data.zonesDiscovered == 1)
		for index = 2, #ZoneConfig.ZONES do
			assert(PlayerData.getZoneState(data, index) == "Seen")
		end
		assert(#PlayerData.getNewZones(data, "NoEvent", ZONE_2 + 50) == 1)
		PlayerData.addRace(data, NO_COINS, "NoEvent", ZONE_2 + 50)
		assert(PlayerData.getZoneState(data, 2) == "Discovered")
		assert(PlayerData.getZoneState(data, 3) == "Seen")
	end,

	["il nome di una zona mai vista non si legge nell'Album né tra le vernici"] = function()
		local data = PlayerData.new()
		assert(not PlayerData.isZoneHidden(data, "NeonCity"))
		for index = 2, #ZoneConfig.ZONES do
			local zoneId = ZoneConfig.ZONES[index].id
			local isHidden = PlayerData.isZoneHidden(data, zoneId)
			assert(isHidden, zoneId)
			local name = Texts.ZONE_NAMES[zoneId]
			assert(Texts.getZoneName(zoneId, isHidden) == Texts.ZONE_HIDDEN_NAME)
			assert(not string.find(Texts.formatPaintLocked(zoneId, isHidden), name, 1, true))
		end
		data.bestLuckyDistance = ZONE_4 + 100
		assert(not PlayerData.isZoneHidden(data, "IceZone"))
		assert(Texts.getZoneName("IceZone", false) == Texts.ZONE_NAMES.IceZone)
		assert(PlayerData.isZoneHidden(data, "LavaZone"))
	end,

	["chi aveva già un record riceve i premi arretrati alla prima corsa normale"] = function()
		local data = PlayerData.new()
		data.bestDistance = ZoneConfig.getZoneStart(3) + 100
		assert(#PlayerData.getNewZones(data, "MegaNitro", ZONE_5) == 0)
		assert(table.concat(PlayerData.getNewZones(data, "NoEvent", 50), " ") == "2 3")
	end,

	["il premio cresce con la zona, in monete intere"] = function()
		local previous = 0
		for index = 2, #ZoneConfig.ZONES do
			local coins = RewardConfig.getZoneCoins(ZoneConfig.getZoneStart(index))
			assert(coins > previous and coins % 1 == 0)
			previous = coins
		end
	end,

	["vince il traguardo più vicino, di ogni tipo"] = function()
		local data = PlayerData.new()
		local best = ZONE_4 - 40
		local goal = finishRace(data, "NoEvent", best, 800)
		assert(goal.kind == "Zone" and goal.zoneId == nil and goal.meters == 40)
		assert(Texts.formatGoal(goal) == "Ti mancano 40 metri alla prossima zona")
		data.bestLuckyDistance = ZONE_4 + 100
		goal = finishRace(data, "NoEvent", best, 800)
		assert(Texts.formatGoal(goal) == "Ti mancano 40 metri alla Zona del Ghiaccio")

		goal = finishRace(data, "NoEvent", best - 10, 800)
		assert(goal.kind == "Record" and goal.meters == 11)

		data.coins = CarConfig.CARS.Bubble.price - 100
		goal = finishRace(data, "NoEvent", 400, 60)
		assert(goal.kind == "Car" and goal.carId == "Bubble" and goal.races == 2)
		assert(Texts.formatGoal(goal) == "Ancora 2 corse come questa per BUBBLE")

		data.coins = 0
		for index = 1, 3 do
			data.souvenirs[SouvenirConfig.SOUVENIRS.NeonCity[index].id] = { "Gold" }
		end
		goal = finishRace(data, "NoEvent", 100, 15)
		assert(goal.kind == "Album" and goal.zoneId == "NeonCity" and goal.missingCount == 1)
	end,

	["dopo un evento raro i suoi metri non contano"] = function()
		local data = PlayerData.new()
		addAllSouvenirs(data)
		addAllCars(data)
		-- Senza un record normale non c'è un punto da cui contare.
		assert(finishRace(data, "MegaNitro", ZONE_4 + 100, 60) == nil)
		data.bestDistance = ZONE_4 - 40
		local goal = finishRace(data, "MegaNitro", ZONE_4 + 100, 60)
		-- Le prime zone non sono ancora scoperte, ma il record le ha già superate.
		assert(goal.kind == "Zone" and goal.zoneId == "IceZone" and goal.isFromRecord)
	end,

	["il traguardo è sempre vero, anche con tutte le auto o tutto l'Album"] = function()
		for _, hasAllCars in { false, true } do
			for _, hasAllSouvenirs in { false, true } do
				local data = PlayerData.new()
				if hasAllCars then
					addAllCars(data)
				end
				if hasAllSouvenirs then
					addAllSouvenirs(data)
				end
				local random = 1
				for race = 1, 3000 do
					random = random * 48271 % 2147483647
					local share = random / 2147483647
					local distance = share ^ 3 * math.min(100 + race * 8, ZoneConfig.ROAD_LENGTH)
					local eventId = if race % 7 == 0 then "MegaNitro" else "NoEvent"
					local distanceCoins = math.round(distance * 0.15)
					data.coins += distanceCoins
					local goal = finishRace(data, eventId, distance, distanceCoins)
					if goal then
						checkGoal(data, goal, eventId, distance, distanceCoins)
					else
						-- Può mancare solo quando non c'è davvero nulla da raggiungere.
						assert(hasAllCars and hasAllSouvenirs, `corsa {race}`)
					end
				end
			end
		end
	end,

	["con tutto completato, e il record appena battuto, non si scrive nulla"] = function()
		local data = PlayerData.new()
		addAllCars(data)
		addAllSouvenirs(data)
		assert(finishRace(data, "NoEvent", ZoneConfig.ROAD_LENGTH, 2700) == nil)
		assert(finishRace(data, "NoEvent", 9000, 1350).kind == "Record")
	end,
}

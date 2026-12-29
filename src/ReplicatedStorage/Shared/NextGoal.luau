--!strict
-- Il traguardo da mostrare a fine corsa: uno solo, il più vicino tra zona, auto, record e Album.
-- Modulo puro. Per confrontarli si stima quante corse servono a raggiungere ognuno.

local CarConfig = require("./CarConfig")
local LuckConfig = require("./LuckConfig")
local PlayerData = require("./PlayerData")
local RewardConfig = require("./RewardConfig")
local SouvenirConfig = require("./SouvenirConfig")
local Types = require("./Types")
local ZoneConfig = require("./ZoneConfig")

type Candidate = {
	goal: Types.Goal,
	races: number,
}

local NextGoal = {}

-- Corse per allungare di gap metri e arrivare a target: più si è vicini, meno ne servono.
local function getDistanceRaces(gap: number, target: number): number
	return 1 + RewardConfig.GOAL_RACES_PER_DOUBLING * gap / target
end

local function getRecordCandidate(data: Types.PlayerData, distance: number): Candidate?
	local gap = data.bestDistance - distance
	if gap <= 0 then
		return nil
	end
	-- Il record va superato, non pareggiato.
	return {
		goal = { kind = "Record", meters = math.floor(gap) + 1 },
		races = getDistanceRaces(gap, data.bestDistance),
	}
end

-- distance è nil dopo un evento raro: i suoi metri non contano, quindi si parte dal record normale.
local function getZoneCandidate(data: Types.PlayerData, distance: number?): Candidate?
	local fromDistance = distance or data.bestDistance
	if fromDistance <= 0 then
		return nil
	end
	for index, zone in ZoneConfig.ZONES do
		local zoneStart = ZoneConfig.getZoneStart(index)
		if zoneStart > data.bestDistance and not table.find(data.zonesDiscovered, index) then
			local gap = zoneStart - fromDistance
			return {
				goal = {
					kind = "Zone",
					zoneId = if PlayerData.isZoneHidden(data, zone.id) then nil else zone.id,
					meters = math.ceil(gap),
					isFromRecord = distance == nil,
				},
				races = getDistanceRaces(gap, zoneStart),
			}
		end
	end
	return nil
end

-- L'auto più economica tra quelle che non si possono ancora comprare.
local function getCarCandidate(
	data: Types.PlayerData,
	isRareEvent: boolean,
	distanceCoins: number
): Candidate?
	local nextCar: Types.CarData? = nil
	for _, car in CarConfig.CAR_LIST do
		if
			car.price > data.coins
			and not PlayerData.ownsCar(data, car.id)
			and (not nextCar or car.price < nextCar.price)
		then
			nextCar = car
		end
	end
	if not nextCar then
		return nil
	end
	local missingCoins = nextCar.price - data.coins
	-- Solo le monete dei metri: record, eventi e zone nuove non si ripetono a ogni corsa.
	local races = math.ceil(missingCoins / math.max(distanceCoins, 1))
	return {
		goal = {
			kind = "Car",
			carId = nextCar.id,
			missingCoins = missingCoins,
			races = if isRareEvent or distanceCoins <= 0 then nil else races,
		},
		races = races,
	}
end

-- La pagina più facile da completare tra le zone scoperte.
local function getAlbumCandidate(data: Types.PlayerData): Candidate?
	local best: Candidate? = nil
	for index, zone in ZoneConfig.ZONES do
		if not table.find(data.zonesDiscovered, index) then
			continue
		end
		local totalCount = #SouvenirConfig.SOUVENIRS[zone.id]
		local missingCount = totalCount - SouvenirConfig.countFound(zone.id, data.souvenirs)
		-- Con k souvenir mancanti, trovarne uno nuovo richiede in media totale / k corse.
		local races = 0
		for count = 1, missingCount do
			races += totalCount / count
		end
		if missingCount > 0 and (not best or races < best.races) then
			local goal: Types.Goal =
				{ kind = "Album", zoneId = zone.id, missingCount = missingCount }
			best = { goal = goal, races = races }
		end
	end
	return best
end

-- Va chiamata dopo aver registrato la corsa. distanceCoins sono le monete date dai metri. nil se non
-- resta nulla da raggiungere.
function NextGoal.getNextGoal(
	data: Types.PlayerData,
	eventId: string,
	distance: number,
	distanceCoins: number
): Types.Goal?
	local isRareEvent = LuckConfig.isRareEvent(eventId)
	local nearest: Candidate? = nil
	local function compare(candidate: Candidate?)
		if candidate and (not nearest or candidate.races < nearest.races) then
			nearest = candidate
		end
	end
	compare(getZoneCandidate(data, if isRareEvent then nil else distance))
	compare(getCarCandidate(data, isRareEvent, distanceCoins))
	if not isRareEvent then
		compare(getRecordCandidate(data, distance))
	end
	compare(getAlbumCandidate(data))
	-- Il controllo dei tipi non vede che compare cambia nearest.
	local found = nearest :: Candidate?
	return if found then found.goal else nil
end

return NextGoal

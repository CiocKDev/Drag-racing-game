--!strict
-- Potenziamenti delle auto: tre statistiche, ognuna con gli stessi livelli. Valori e prezzi si ricavano
-- dall'auto successiva in CarConfig: un'auto nuova non chiede altri numeri.

local CarConfig = require("./CarConfig")
local Types = require("./Types")

-- Nell'ordine in cui si mostrano. Gli id sono salvati nei dati dei giocatori.
local STAT_IDS: { string } = { "BaseSpeed", "StartSpeed", "ShiftSpeed" }

local MAX_LEVEL = 4
-- A livello massimo ogni statistica supera di poco quella dell'auto successiva appena comprata.
local MAX_LEVEL_LEAD = 1.05 -- provvisorio
-- Potenziare tutto costa questa parte del prezzo dell'auto successiva.
local TOTAL_PRICE_SHARE = 0.6 -- provvisorio
-- L'ultima auto non ne ha una dopo: si fa finta che sia più forte e più cara di così.
local AFTER_LAST_STAT_FACTOR = 1.2 -- provvisorio
local AFTER_LAST_PRICE_FACTOR = 2 -- provvisorio

local UpgradeConfig = {
	STAT_IDS = STAT_IDS,
	MAX_LEVEL = MAX_LEVEL,
}

local function readStat(car: Types.CarData, statId: string): number
	if statId == "BaseSpeed" then
		return car.baseSpeedKmh
	elseif statId == "StartSpeed" then
		return car.startSpeedKmh
	end
	return car.shiftSpeedKmh
end

local function getNextCar(car: Types.CarData): Types.CarData?
	local index = table.find(CarConfig.CAR_LIST, CarConfig.CARS[car.id])
	return if index then CarConfig.CAR_LIST[index + 1] else nil
end

function UpgradeConfig.isStat(statId: string): boolean
	return table.find(STAT_IDS, statId) ~= nil
end

function UpgradeConfig.getLevel(upgrades: Types.CarUpgrades, statId: string): number
	return math.clamp(upgrades[statId] or 0, 0, MAX_LEVEL)
end

-- I dettagli da mostrare sull'auto, uno per ogni livello comprato: sono i nomi dei Model nella cartella
-- Upgrades del suo modello, per esempio StartSpeed2.
function UpgradeConfig.getDetailNames(upgrades: Types.CarUpgrades): { string }
	local names = {}
	for _, statId in STAT_IDS do
		for level = 1, UpgradeConfig.getLevel(upgrades, statId) do
			table.insert(names, statId .. level)
		end
	end
	return names
end

-- I km/h di una statistica a un certo livello. car è l'auto di CarConfig, senza potenziamenti.
function UpgradeConfig.getStat(car: Types.CarData, statId: string, level: number): number
	local startValue = readStat(car, statId)
	local nextCar = getNextCar(car)
	local nextValue = if nextCar
		then readStat(nextCar, statId)
		else startValue * AFTER_LAST_STAT_FACTOR
	local maxValue = math.max(math.round(nextValue * MAX_LEVEL_LEAD), nextValue + 1)
	return math.round(startValue + (maxValue - startValue) * level / MAX_LEVEL)
end

-- Monete per arrivare a questo livello da quello prima. Ogni livello costa più del precedente.
function UpgradeConfig.getPrice(car: Types.CarData, level: number): number
	local nextCar = getNextCar(car)
	local nextPrice = if nextCar then nextCar.price else car.price * AFTER_LAST_PRICE_FACTOR
	local levelShare = level / (MAX_LEVEL * (MAX_LEVEL + 1) / 2)
	return math.round(nextPrice * TOTAL_PRICE_SHARE * levelShare / #STAT_IDS)
end

-- L'auto con cui si corre davvero.
function UpgradeConfig.getUpgradedCar(
	car: Types.CarData,
	upgrades: Types.CarUpgrades
): Types.CarData
	local function getValue(statId: string): number
		return UpgradeConfig.getStat(car, statId, UpgradeConfig.getLevel(upgrades, statId))
	end
	local upgradedCar = table.clone(car)
	upgradedCar.baseSpeedKmh = getValue("BaseSpeed")
	upgradedCar.startSpeedKmh = getValue("StartSpeed")
	upgradedCar.shiftSpeedKmh = getValue("ShiftSpeed")
	return CarConfig.createCar(upgradedCar)
end

return UpgradeConfig

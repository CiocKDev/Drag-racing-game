--!strict
-- Forma e valori iniziali dei dati salvati di un giocatore. Modulo puro: li salva DataService.
-- Un campo nuovo si aggiunge qui con il suo valore iniziale: chi ha già giocato lo riceve al rientro.
-- Se invece cambia la forma di un campo, va aumentata version e scritta la conversione.

local CarConfig = require("./CarConfig")
local ContainerConfig = require("./ContainerConfig")
local GhostConfig = require("./GhostConfig")
local LuckConfig = require("./LuckConfig")
local RewardConfig = require("./RewardConfig")
local SouvenirConfig = require("./SouvenirConfig")
local Types = require("./Types")
local UpgradeConfig = require("./UpgradeConfig")
local ZoneConfig = require("./ZoneConfig")

local PlayerData = {}

function PlayerData.new(): Types.PlayerData
	return {
		version = 1,
		coins = 0,
		ownedCars = { CarConfig.DEFAULT_CAR_ID },
		selectedCar = CarConfig.DEFAULT_CAR_ID,
		upgrades = {},
		bestDistance = 0,
		bestLuckyDistance = 0,
		worldEndCount = 0,
		wins = 0,
		races = 0,
		rankedRaces = 0,
		rankedStreak = 0,
		averageShare = 0,
		zonesDiscovered = { 1 },
		tutorialDone = false,
		souvenirs = {},
		paints = {},
		selectedPaint = "",
		boxLastClaim = 0,
		missions = {},
		dailyGift = { lastDay = 0, count = 0 },
		settings = { music = 1, sfx = 1, reducedMotion = false, quality = "Auto" },
	}
end

-- Il record battuto da una corsa finita a distance metri; nil se nessuno. Gli eventi rari hanno un
-- record a parte: altrimenti dopo un colpo di fortuna in Solo non resterebbe nulla da battere.
function PlayerData.getNewRecord(
	data: Types.PlayerData,
	eventId: string,
	distance: number
): Types.RecordKind?
	if LuckConfig.isRareEvent(eventId) then
		return if distance > data.bestLuckyDistance then "Lucky" else nil
	end
	return if distance > data.bestDistance then "Normal" else nil
end

-- Le zone raggiunte per la prima volta da una corsa finita a distance metri, comprese quelle
-- attraversate. Gli eventi rari non ne scoprono. Si parte dal record normale, non solo da questa corsa:
-- così chi ha giocato prima che esistessero i premi li riceve comunque.
function PlayerData.getNewZones(
	data: Types.PlayerData,
	eventId: string,
	distance: number
): { number }
	local newZones = {}
	if LuckConfig.isRareEvent(eventId) then
		return newZones
	end
	for index = 1, ZoneConfig.getZoneIndexAt(math.max(distance, data.bestDistance)) do
		if not table.find(data.zonesDiscovered, index) then
			table.insert(newZones, index)
		end
	end
	return newZones
end

-- Seen: vista solo grazie a un evento raro, con il premio ancora da conquistare.
function PlayerData.getZoneState(data: Types.PlayerData, zoneIndex: number): Types.ZoneState
	if table.find(data.zonesDiscovered, zoneIndex) then
		return "Discovered"
	end
	local farthestDistance = math.max(data.bestDistance, data.bestLuckyDistance)
	return if zoneIndex <= ZoneConfig.getZoneIndexAt(farthestDistance) then "Seen" else "Hidden"
end

-- true se una sua corsa è finita nell'ultima zona, anche grazie a un evento: il suo nome va in fondo
-- alla strada.
function PlayerData.hasReachedEnd(data: Types.PlayerData): boolean
	return ZoneConfig.isLastZone(math.max(data.bestDistance, data.bestLuckyDistance))
end

-- true se il giocatore non è mai stato in questa zona: il suo nome non va scritto da nessuna parte.
function PlayerData.isZoneHidden(data: Types.PlayerData, zoneId: string): boolean
	for index, zone in ZoneConfig.ZONES do
		if zone.id == zoneId then
			return PlayerData.getZoneState(data, index) == "Hidden"
		end
	end
	return true
end

-- Una corsa finita (isWin: vinta contro altri): la conta, aggiunge le sue monete, segna le zone scoperte e aggiorna il record che
-- le spetta.
function PlayerData.addRace(
	data: Types.PlayerData,
	reward: Types.RaceReward,
	eventId: string,
	distance: number,
	isWin: boolean?
)
	for _, zoneIndex in PlayerData.getNewZones(data, eventId, distance) do
		table.insert(data.zonesDiscovered, zoneIndex)
	end
	local newRecord = PlayerData.getNewRecord(data, eventId, distance)
	if newRecord == "Normal" then
		data.bestDistance = distance
	elseif newRecord == "Lucky" then
		data.bestLuckyDistance = distance
	end
	data.races += 1
	if isWin then
		data.wins += 1
	end
	data.coins += RewardConfig.getTotalCoins(reward)
end

-- Aggiorna bravura e serie, da cui dipende la forza delle ombre. isGoodResult è nil se la gara non
-- cambia la serie: in Solo e nei pareggi.
function PlayerData.addForm(
	data: Types.PlayerData,
	car: Types.CarData,
	luckResult: Types.LuckResult,
	isGoodResult: boolean?
)
	-- Un evento raro è fortuna, non bravura.
	if not LuckConfig.isRareEvent(luckResult.eventId) then
		local share = luckResult.distance / car.potential
		data.averageShare = if data.averageShare > 0
			then data.averageShare + (share - data.averageShare) * GhostConfig.SHARE_UPDATE
			else share
	end
	if isGoodResult == nil then
		return
	end
	data.rankedRaces += 1
	data.rankedStreak = if isGoodResult
		then math.max(data.rankedStreak, 0) + 1
		else math.min(data.rankedStreak, 0) - 1
end

function PlayerData.ownsPaint(data: Types.PlayerData, paintId: string): boolean
	return table.find(data.paints, paintId) ~= nil
end

-- Se la pagina di questo souvenir è completa ne sblocca la vernice; nil se manca qualcosa o c'era già.
local function unlockPaint(data: Types.PlayerData, souvenirId: string): string?
	local paint = SouvenirConfig.getSouvenirPaint(souvenirId)
	if not paint or PlayerData.ownsPaint(data, paint.id) then
		return nil
	end
	local foundCount = SouvenirConfig.countFound(paint.zoneId, data.souvenirs)
	if foundCount < #SouvenirConfig.SOUVENIRS[paint.zoneId] then
		return nil
	end
	table.insert(data.paints, paint.id)
	return paint.id
end

-- Mette nell'Album un souvenir trovato con quest'auto. Se questa versione c'è già, dà monete. Se
-- completa la pagina, sblocca la vernice.
function PlayerData.addSouvenir(
	data: Types.PlayerData,
	souvenirId: string,
	version: Types.SouvenirVersion,
	car: Types.CarData
): Types.SouvenirDrop
	local foundVersions = data.souvenirs[souvenirId] or {}
	local duplicateCoins = 0
	if table.find(foundVersions, version) then
		duplicateCoins = SouvenirConfig.getDuplicateCoins(car)
		data.coins += duplicateCoins
	else
		table.insert(foundVersions, version)
		data.souvenirs[souvenirId] = foundVersions
	end
	return {
		souvenirId = souvenirId,
		version = version,
		duplicateCoins = duplicateCoins,
		unlockedPaintId = unlockPaint(data, souvenirId),
	}
end

function PlayerData.ownsCar(data: Types.PlayerData, carId: string): boolean
	return table.find(data.ownedCars, carId) ~= nil
end

-- L'auto scelta, senza potenziamenti. Se quella salvata non esiste più, si torna alla prima.
function PlayerData.getSelectedCar(data: Types.PlayerData): Types.CarData
	return CarConfig.CARS[data.selectedCar] or CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
end

function PlayerData.getUpgrades(data: Types.PlayerData, carId: string): Types.CarUpgrades
	return data.upgrades[carId] or {}
end

-- Compra il livello successivo di una statistica.
function PlayerData.buyUpgrade(
	data: Types.PlayerData,
	carId: string,
	statId: string
): Types.ShopResult
	local car = CarConfig.CARS[carId]
	if not car or not UpgradeConfig.isStat(statId) then
		return "Unavailable"
	elseif not PlayerData.ownsCar(data, carId) then
		return "NotOwned"
	end
	local upgrades = PlayerData.getUpgrades(data, carId)
	local nextLevel = UpgradeConfig.getLevel(upgrades, statId) + 1
	if nextLevel > UpgradeConfig.MAX_LEVEL then
		return "MaxLevel"
	end
	local price = UpgradeConfig.getPrice(car, nextLevel)
	if data.coins < price then
		return "NotEnoughCoins"
	end
	data.coins -= price
	upgrades[statId] = nextLevel
	data.upgrades[carId] = upgrades
	return "Done"
end

-- Compra un'auto e la sceglie subito. Controllo e pagamento stanno nella stessa funzione, senza
-- attese in mezzo: una seconda richiesta rapida trova l'auto già comprata e non paga.
function PlayerData.buyCar(data: Types.PlayerData, carId: string): Types.ShopResult
	local car = CarConfig.CARS[carId]
	if not car then
		return "Unavailable"
	elseif PlayerData.ownsCar(data, carId) then
		return "AlreadyOwned"
	elseif data.coins < car.price then
		return "NotEnoughCoins"
	end
	data.coins -= car.price
	table.insert(data.ownedCars, carId)
	data.selectedCar = carId
	return "Done"
end

-- Paga un container e dà l'auto estratta, o le monete se c'era già; roll è un numero casuale da 0 a 1.
-- L'auto in uso non cambia. Come in buyCar, tutto avviene senza attese in mezzo.
function PlayerData.openContainer(
	data: Types.PlayerData,
	containerId: string,
	roll: number
): Types.ContainerResult
	local container = ContainerConfig.CONTAINERS[containerId]
	if not container then
		return { result = "Unavailable" }
	elseif data.coins < container.price then
		return { result = "NotEnoughCoins" }
	end
	data.coins -= container.price
	local carId = ContainerConfig.pickCarId(container, roll)
	local duplicateCoins = 0
	if PlayerData.ownsCar(data, carId) then
		duplicateCoins = ContainerConfig.getDuplicateCoins(carId)
		data.coins += duplicateCoins
	else
		table.insert(data.ownedCars, carId)
	end
	return { result = "Done", carId = carId, duplicateCoins = duplicateCoins }
end

function PlayerData.selectCar(data: Types.PlayerData, carId: string): Types.ShopResult
	if not CarConfig.CARS[carId] then
		return "Unavailable"
	elseif not PlayerData.ownsCar(data, carId) then
		return "NotOwned"
	end
	data.selectedCar = carId
	return "Done"
end

-- La vernice in uso, vuota per il colore originale. Vale per qualsiasi auto si guidi.
function PlayerData.getSelectedPaint(data: Types.PlayerData): string
	local paint = SouvenirConfig.getPaint(data.selectedPaint)
	return if paint and PlayerData.ownsPaint(data, paint.id) then paint.id else ""
end

-- paintId vuoto rimette il colore originale.
function PlayerData.selectPaint(data: Types.PlayerData, paintId: string): Types.ShopResult
	if paintId ~= "" then
		if not SouvenirConfig.getPaint(paintId) then
			return "Unavailable"
		elseif not PlayerData.ownsPaint(data, paintId) then
			return "PaintLocked"
		end
	end
	data.selectedPaint = paintId
	return "Done"
end

return PlayerData

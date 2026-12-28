--!strict
-- Forma e valori iniziali dei dati salvati di un giocatore. Modulo puro: li salva DataService.
-- Un campo nuovo si aggiunge qui con il suo valore iniziale: chi ha già giocato lo riceve al rientro.
-- Se invece cambia la forma di un campo, va aumentata version e scritta la conversione.

local CarConfig = require("./CarConfig")
local LuckConfig = require("./LuckConfig")
local RewardConfig = require("./RewardConfig")
local Types = require("./Types")

local PlayerData = {}

function PlayerData.new(): Types.PlayerData
	return {
		version = 1,
		coins = 0,
		ownedCars = { CarConfig.DEFAULT_CAR_ID },
		selectedCar = CarConfig.DEFAULT_CAR_ID,
		bestDistance = 0,
		bestLuckyDistance = 0,
		worldEndCount = 0,
		wins = 0,
		races = 0,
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

-- Una corsa finita: la conta, aggiunge le sue monete e aggiorna il record che le spetta.
function PlayerData.addRace(
	data: Types.PlayerData,
	reward: Types.RaceReward,
	eventId: string,
	distance: number
)
	local newRecord = PlayerData.getNewRecord(data, eventId, distance)
	if newRecord == "Normal" then
		data.bestDistance = distance
	elseif newRecord == "Lucky" then
		data.bestLuckyDistance = distance
	end
	data.races += 1
	data.coins += RewardConfig.getTotalCoins(reward)
end

return PlayerData

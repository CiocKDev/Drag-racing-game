--!strict
-- Forma e valori iniziali dei dati salvati di un giocatore. Modulo puro: li salva DataService.
-- Un campo nuovo si aggiunge qui con il suo valore iniziale: chi ha già giocato lo riceve al rientro.
-- Se invece cambia la forma di un campo, va aumentata version e scritta la conversione.

local CarConfig = require("./CarConfig")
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

-- Una corsa finita: la conta e aggiunge le sue monete.
function PlayerData.addRace(data: Types.PlayerData, reward: Types.RaceReward)
	data.races += 1
	data.coins += reward.distanceCoins + reward.eventCoins
end

return PlayerData

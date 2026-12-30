--!strict
-- Monete date da una corsa. Le corse normali pagano i metri; gli eventi rari pagano un premio legato
-- all'auto e non ai metri, altrimenti un colpo di fortuna comprerebbe subito le auto migliori.

local Types = require("./Types")

-- Premio degli eventi rari, in potenziali dell'auto: 1 vale quanto una buona corsa senza eventi.
-- La chiave è l'id in LuckConfig. Un evento che non è qui paga tutti i metri, come una corsa normale.
local RARE_EVENT_POTENTIALS: { [string]: number } = {
	MegaNitro = 1, -- provvisorio
	AbyssWave = 1.7, -- provvisorio
	SystemError = 1.7, -- provvisorio
	Supernova = 1.7, -- provvisorio
	CrazyRocket = 2.5, -- provvisorio
	CosmicPortal = 5, -- provvisorio
	WorldEnd = 8, -- provvisorio
}

local RewardConfig = {
	COINS_PER_METER = 1, -- provvisorio
	-- Quanto vale ogni risultato rispetto a una vittoria 1v1. Chi perde l'1v1 non prende nulla.
	SOLO_FACTOR = 0.15, -- provvisorio
	-- Il Solo quando si batte il record normale.
	SOLO_RECORD_FACTOR = 0.2, -- provvisorio
	DUEL_WIN_FACTOR = 1, -- provvisorio
	-- A testa. Più del record in Solo, meno dell'ultimo posto premiato nel Multiplayer.
	DUEL_DRAW_FACTOR = 0.4, -- provvisorio
	-- Vittoria in una gara tra amici: più del Solo, meno di una vittoria in coda. A ogni vittoria contro la
	-- stessa compagnia il premio è questa quota della precedente.
	FRIEND_WIN_FACTOR = 0.7, -- provvisorio
	FRIEND_REPEAT_DECAY = 0.85, -- provvisorio
	-- Nel Multiplayer paga solo questa quota di posti, dal primo in giù (arrotondata per eccesso): 3 su 5.
	PAID_PLACES_SHARE = 0.5,
	FIRST_PLACE_FACTOR = 1.5, -- provvisorio
	LAST_PAID_PLACE_FACTOR = 0.6, -- provvisorio
	RARE_EVENT_POTENTIALS = RARE_EVENT_POTENTIALS,
	-- Premio unico di una zona, per ogni metro dal via al suo inizio.
	ZONE_COINS_PER_METER = 0.5, -- provvisorio
	-- Per scegliere il traguardo più vicino: corse stimate per raddoppiare la distanza.
	GOAL_RACES_PER_DOUBLING = 10, -- provvisorio
}

-- Quanti posti prendono monete nel Multiplayer.
function RewardConfig.getPaidPlaces(racerCount: number): number
	return math.ceil(racerCount * RewardConfig.PAID_PLACES_SHARE)
end

-- Per quanto si moltiplicano le monete. place è la posizione in classifica, da 1; isTied conta solo
-- nell'1v1.
function RewardConfig.getResultFactor(
	mode: Types.RaceMode,
	place: number,
	racerCount: number,
	isTied: boolean?
): number
	if mode == "Solo" then
		return RewardConfig.SOLO_FACTOR
	elseif mode == "Duel" and isTied then
		return RewardConfig.DUEL_DRAW_FACTOR
	elseif mode == "Duel" then
		return if place == 1 then RewardConfig.DUEL_WIN_FACTOR else 0
	end
	local paidPlaces = RewardConfig.getPaidPlaces(racerCount)
	if place > paidPlaces then
		return 0
	end
	local progress = (place - 1) / math.max(paidPlaces - 1, 1)
	local first = RewardConfig.FIRST_PLACE_FACTOR
	return first + (RewardConfig.LAST_PAID_PLACE_FACTOR - first) * progress
end

-- previousWins: quante volte chi vince ha già battuto la stessa compagnia in una gara tra amici.
function RewardConfig.getFriendWinFactor(previousWins: number): number
	return RewardConfig.FRIEND_WIN_FACTOR * RewardConfig.FRIEND_REPEAT_DECAY ^ previousWins
end

-- Nelle gare tra amici paga solo chi vince: pareggio e sconfitta non danno monete per la corsa.
function RewardConfig.getPrivateResultFactor(
	place: number,
	isTied: boolean,
	previousWins: number
): number
	if place ~= 1 or isTied then
		return 0
	end
	return RewardConfig.getFriendWinFactor(previousWins)
end

-- normalDistance sono i metri della corsa senza l'evento, distance quelli del risultato;
-- resultFactor viene da getResultFactor.
function RewardConfig.getRaceReward(
	car: Types.CarData,
	eventId: string,
	normalDistance: number,
	distance: number,
	resultFactor: number
): Types.RaceReward
	local function toCoins(meters: number): number
		return math.round(meters * RewardConfig.COINS_PER_METER * resultFactor)
	end
	local eventPotentials = RARE_EVENT_POTENTIALS[eventId]
	if not eventPotentials then
		return { distanceCoins = toCoins(distance), eventCoins = 0, recordCoins = 0, zoneCoins = 0 }
	end
	return {
		distanceCoins = toCoins(normalDistance),
		eventCoins = toCoins(car.potential * eventPotentials),
		recordCoins = 0,
		zoneCoins = 0,
	}
end

-- Monete in più per aver battuto in Solo il record normale.
function RewardConfig.getRecordCoins(distance: number): number
	local extraFactor = RewardConfig.SOLO_RECORD_FACTOR - RewardConfig.SOLO_FACTOR
	return math.round(distance * RewardConfig.COINS_PER_METER * extraFactor)
end

-- Premio unico per la scoperta di una zona che inizia a zoneStart metri.
function RewardConfig.getZoneCoins(zoneStart: number): number
	return math.round(zoneStart * RewardConfig.ZONE_COINS_PER_METER)
end

function RewardConfig.getTotalCoins(reward: Types.RaceReward): number
	return reward.distanceCoins + reward.eventCoins + reward.recordCoins + reward.zoneCoins
end

return RewardConfig

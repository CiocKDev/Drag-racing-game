--!strict
-- Monete date da una corsa. Le corse normali pagano i metri; gli eventi rari pagano un premio legato
-- all'auto e non ai metri, altrimenti un colpo di fortuna comprerebbe subito le auto migliori.

local Types = require("./Types")

-- Premio degli eventi rari, in potenziali dell'auto: 1 vale quanto una buona corsa senza eventi.
-- La chiave è l'id in LuckConfig. Un evento che non è qui paga tutti i metri, come una corsa normale.
local RARE_EVENT_POTENTIALS: { [string]: number } = {
	MegaNitro = 1, -- provvisorio
	CrazyRocket = 2.5, -- provvisorio
	CosmicPortal = 5, -- provvisorio
	WorldEnd = 10, -- provvisorio
}

local RewardConfig = {
	COINS_PER_METER = 1, -- provvisorio
	RARE_EVENT_POTENTIALS = RARE_EVENT_POTENTIALS,
}

local function toCoins(meters: number): number
	return math.round(meters * RewardConfig.COINS_PER_METER)
end

-- normalDistance sono i metri della corsa senza l'evento, distance quelli del risultato.
function RewardConfig.getRaceReward(
	car: Types.CarData,
	eventId: string,
	normalDistance: number,
	distance: number
): Types.RaceReward
	local eventPotentials = RARE_EVENT_POTENTIALS[eventId]
	if not eventPotentials then
		return { distanceCoins = toCoins(distance), eventCoins = 0 }
	end
	return {
		distanceCoins = toCoins(normalDistance),
		eventCoins = toCoins(car.potential * eventPotentials),
	}
end

return RewardConfig

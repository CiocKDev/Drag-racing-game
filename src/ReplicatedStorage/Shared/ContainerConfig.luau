--!strict
-- I container della lobby: ognuno contiene un'auto intera, estratta a caso (GDD 9.4). Per aggiungerne uno
-- basta una voce qui, con il suo nome in Texts.CONTAINER_NAMES: la lobby gli fa posto da sola.
-- Le stesse percentuali si mostrano ai giocatori e si usano per estrarre.

local CarConfig = require("./CarConfig")
local Types = require("./Types")

-- Un'auto che si ha già rende questa parte del suo prezzo: sempre meno di quanto costa il container.
local DUPLICATE_PRICE_SHARE = 0.2 -- provvisorio
-- Quanto si tiene premuto per comprare. Il server ignora una seconda richiesta arrivata prima
-- dell'altro tempo, che perciò deve restare più corto.
local HOLD_SECONDS = 0.8 -- provvisorio
local MIN_SECONDS_BETWEEN_OPENINGS = 0.6 -- provvisorio

-- In ordine di prezzo. In ognuno le percentuali sommano a 100.
local CONTAINER_LIST: { Types.ContainerData } = {
	{
		id = "Street",
		price = 12000, -- provvisorio
		colorHex = "#2F7FD6", -- provvisorio
		accentHex = "#28F0FF", -- provvisorio
		-- provvisorio
		items = {
			{ carId = "Bubble", percent = 45 },
			{ carId = "Bassline", percent = 30 },
			{ carId = "Zigzag", percent = 18 },
			{ carId = "NeonKitsune", percent = 7 },
		},
	},
	{
		id = "Sport",
		price = 80000, -- provvisorio
		colorHex = "#C8372D", -- provvisorio
		accentHex = "#FF9A3D", -- provvisorio
		-- provvisorio
		items = {
			{ carId = "NeonKitsune", percent = 45 },
			{ carId = "Frostbite", percent = 32 },
			{ carId = "Hothead", percent = 17 },
			{ carId = "SugarRush", percent = 6 },
		},
	},
	{
		id = "Legendary",
		price = 1200000, -- provvisorio
		colorHex = "#4A2A80", -- provvisorio
		accentHex = "#FFD23C", -- provvisorio
		-- provvisorio
		items = {
			{ carId = "RaptorX", percent = 55 },
			{ carId = "DeepDrift", percent = 30 },
			{ carId = "Glitch", percent = 11 },
			{ carId = "NovaPrime", percent = 4 },
		},
	},
}

-- La chiave è l'id.
local CONTAINERS: { [string]: Types.ContainerData } = {}
for _, container in CONTAINER_LIST do
	CONTAINERS[container.id] = container
end

local ContainerConfig = {
	CONTAINER_LIST = CONTAINER_LIST,
	CONTAINERS = CONTAINERS,
	HOLD_SECONDS = HOLD_SECONDS,
	MIN_SECONDS_BETWEEN_OPENINGS = MIN_SECONDS_BETWEEN_OPENINGS,
}

-- L'auto estratta; roll è un numero casuale da 0 a 1.
function ContainerConfig.pickCarId(container: Types.ContainerData, roll: number): string
	local reachedPercent = 0
	for _, item in container.items do
		reachedPercent += item.percent
		if roll * 100 < reachedPercent then
			return item.carId
		end
	end
	return container.items[#container.items].carId
end

-- Le monete date al posto di un'auto che si ha già.
function ContainerConfig.getDuplicateCoins(carId: string): number
	return math.round(CarConfig.CARS[carId].price * DUPLICATE_PRICE_SHARE)
end

return ContainerConfig

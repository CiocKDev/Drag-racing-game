--!strict
-- Gli eventi del momento fortuna. Scattano quando la rarità finale raggiunge minRarity; solo
-- FINE DEL MONDO dipende da un'estrazione a parte, la scintilla. Ogni evento chiede anche una
-- bravura minima: più è potente, più cambi bisogna azzeccare. I più potenti chiedono anche un'auto di
-- una certa fascia.
-- La scena di qualsiasi evento può finire oltre i 15 secondi della corsa: RaceMath sposta l'arrivo.

local Types = require("./Types")

-- Dal livello 0 in su: vale l'ultima riga con minRarity raggiunta.
local EVENTS: { Types.LuckEvent } = {
	{
		id = "NoEvent",
		minRarity = 2,
		minHitShare = 0,
		minCarTier = 1,
		distanceFactor = 1,
		suspenseSeconds = 1.5, -- provvisorio
		sceneSeconds = 0,
	},
	{
		id = "Tailwind",
		minRarity = 10000000, -- provvisorio
		minHitShare = 0.4, -- provvisorio
		minCarTier = 1,
		distanceFactor = 1.1, -- provvisorio
		suspenseSeconds = 1.5, -- provvisorio
		sceneSeconds = 1.5, -- provvisorio
		sound = "Wind",
	},
	{
		id = "SuperTurbo",
		minRarity = 100000000, -- provvisorio
		minHitShare = 0.4, -- provvisorio
		minCarTier = 1,
		distanceFactor = 1.3, -- provvisorio
		suspenseSeconds = 1.5, -- provvisorio
		sceneSeconds = 1.5, -- provvisorio
		sound = "Turbo",
	},
	{
		id = "MegaNitro",
		minRarity = 2000000000, -- provvisorio
		minHitShare = 0.6, -- provvisorio
		minCarTier = 2,
		distanceFactor = 2, -- provvisorio
		suspenseSeconds = 2, -- provvisorio
		sceneSeconds = 4, -- provvisorio
		sound = "Nitro",
	},
	{
		id = "CrazyRocket",
		minRarity = 40000000000, -- provvisorio
		minHitShare = 0.8, -- provvisorio
		minCarTier = 3,
		distanceFactor = 3.5, -- provvisorio
		suspenseSeconds = 2.5, -- provvisorio
		sceneSeconds = 10, -- provvisorio
		sound = "Launch",
	},
	{
		id = "CosmicPortal",
		minRarity = 400000000000, -- provvisorio
		minHitShare = 1, -- provvisorio
		minCarTier = 4,
		distanceFactor = 6, -- provvisorio
		suspenseSeconds = 3, -- provvisorio
		sceneSeconds = 11, -- provvisorio
		sound = "Warp",
	},
}

-- L'evento che può capitare solo con una certa auto; la chiave è l'id in CarConfig. Sta tra Mega Nitro
-- e Razzo Impazzito: abbastanza comune da farsi vedere da chi ha faticato per comprarla.
local OWN_EVENTS: { [string]: Types.LuckEvent } = {
	-- Un'onda gigante solleva l'auto e la porta avanti.
	DeepDrift = {
		id = "AbyssWave",
		minRarity = 8000000000, -- provvisorio
		minHitShare = 0.8, -- provvisorio
		minCarTier = 4,
		distanceFactor = 2.7, -- provvisorio
		suspenseSeconds = 2.5, -- provvisorio
		sceneSeconds = 5, -- provvisorio
		sound = "Wave",
	},
	-- L'auto si scompone in pixel e si ricompone più avanti.
	Glitch = {
		id = "SystemError",
		minRarity = 8000000000, -- provvisorio
		minHitShare = 0.8, -- provvisorio
		minCarTier = 4,
		distanceFactor = 2.7, -- provvisorio
		suspenseSeconds = 2.5, -- provvisorio
		sceneSeconds = 5, -- provvisorio
		sound = "Zaps",
	},
	-- Il motore a stella esplode e spara l'auto in avanti.
	NovaPrime = {
		id = "Supernova",
		minRarity = 8000000000, -- provvisorio
		minHitShare = 0.8, -- provvisorio
		minCarTier = 4,
		distanceFactor = 2.7, -- provvisorio
		suspenseSeconds = 2.5, -- provvisorio
		sceneSeconds = 5, -- provvisorio
		sound = "Star",
	},
}

-- EVENTS più l'evento proprio, in ordine di rarità, per le auto che ne hanno uno.
local eventsByCar: { [string]: { Types.LuckEvent } } = {}
for carId, ownEvent in OWN_EVENTS do
	local events = table.clone(EVENTS)
	table.insert(events, ownEvent)
	table.sort(events, function(a: Types.LuckEvent, b: Types.LuckEvent): boolean
		return a.minRarity < b.minRarity
	end)
	eventsByCar[carId] = events
end

local WORLD_END: Types.LuckEvent = {
	id = "WorldEnd",
	-- La rarità mostrata: i click da soli si fermano prima (RaceConfig.MAX_CLICK_RARITY).
	minRarity = 1000000000000,
	-- Solo a chi azzecca tutti i cambi.
	minHitShare = 1,
	minCarTier = 1,
	-- Non dipende dall'auto: il punto di arrivo sta nelle due quote qui sotto.
	distanceFactor = 1,
	suspenseSeconds = 3.5, -- provvisorio
	sceneSeconds = 8, -- provvisorio
	-- Nessun suono: silenzio e poi la sua musica (SoundConfig.MUSIC.WorldEnd).
}

-- Da qui in su gli eventi sono rari: record a parte e premio che non dipende dai metri.
local FIRST_RARE_EVENT_ID = "MegaNitro"

local LuckConfig = {
	EVENTS = EVENTS,
	OWN_EVENTS = OWN_EVENTS,
	WORLD_END = WORLD_END,
	-- La scintilla: probabilità vera di FINE DEL MONDO per chi azzecca tutti i cambi.
	WORLD_END_CHANCE = 1 / 1000,
	-- FINE DEL MONDO si ferma tra queste due quote della strada, da cui si vede il monumento. Gli altri eventi non superano la
	-- prima; oltre la seconda resta lo spazio per la frenata.
	WORLD_END_MIN_SHARE = 0.985, -- provvisorio
	WORLD_END_MAX_SHARE = 0.99, -- provvisorio
	-- Oltre questa quota della strada gli altri eventi rendono sempre meno, senza mai raggiungere
	-- WORLD_END_MIN_SHARE: così un'auto migliore va sempre un po' più lontano.
	SLOWDOWN_SHARE = 0.5, -- provvisorio
	-- Chi azzecca meno di questa quota di cambi non supera mai questa rarità, per quanto sia fortunato:
	-- con la prima auto sono meno di 100 metri.
	BAD_RUN_HIT_SHARE = 0.4, -- provvisorio
	BAD_RUN_MAX_RARITY = 300, -- provvisorio
}

function LuckConfig.getEvent(eventId: string): Types.LuckEvent?
	if eventId == WORLD_END.id then
		return WORLD_END
	end
	for _, event in EVENTS do
		if event.id == eventId then
			return event
		end
	end
	for _, event in OWN_EVENTS do
		if event.id == eventId then
			return event
		end
	end
	return nil
end

-- Gli eventi possibili in una corsa con quest'auto, compresi quelli di fascia troppo alta e senza
-- FINE DEL MONDO.
function LuckConfig.getEvents(car: Types.CarData): { Types.LuckEvent }
	return eventsByCar[car.id] or EVENTS
end

function LuckConfig.isRareEvent(eventId: string): boolean
	local event = LuckConfig.getEvent(eventId)
	local firstRareEvent = LuckConfig.getEvent(FIRST_RARE_EVENT_ID)
	return event ~= nil and firstRareEvent ~= nil and event.minRarity >= firstRareEvent.minRarity
end

-- L'evento che spetta a una rarità ottenuta con i click.
function LuckConfig.getEventForRarity(rarity: number, car: Types.CarData): Types.LuckEvent
	local reached = EVENTS[1]
	for _, event in LuckConfig.getEvents(car) do
		if rarity >= event.minRarity then
			reached = event
		end
	end
	return reached
end

-- La rarità più alta permessa a chi azzecca questa quota di cambi con quest'auto: si ferma
-- appena sotto il primo evento che non può avere, così numero ed evento vanno sempre d'accordo.
function LuckConfig.getMaxRarity(hitShare: number, car: Types.CarData): number
	if hitShare < LuckConfig.BAD_RUN_HIT_SHARE then
		return LuckConfig.BAD_RUN_MAX_RARITY
	end
	for _, event in LuckConfig.getEvents(car) do
		if event.minHitShare > hitShare or event.minCarTier > car.tier then
			return event.minRarity - 1
		end
	end
	return WORLD_END.minRarity - 1
end

return LuckConfig

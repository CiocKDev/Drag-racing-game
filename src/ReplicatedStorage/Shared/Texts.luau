--!strict
-- Tutti i testi mostrati ai giocatori.

-- La chiave è l'id in ZoneConfig.
local ZONE_NAMES: { [string]: string } = {
	NeonCity = "CITTÀ AL NEON",
	TropicalBeach = "SPIAGGIA TROPICALE",
	DesertCanyon = "CANYON DEL DESERTO",
	IceZone = "ZONA DEL GHIACCIO",
	LavaZone = "ZONA DELLA LAVA",
	CandyWorld = "MONDO DELLE CARAMELLE",
	DinosaurJungle = "GIUNGLA DEI DINOSAURI",
	UnderwaterAbyss = "ABISSO SOTTOMARINO",
	CyberCity = "CYBER CITTÀ",
	OuterSpace = "SPAZIO",
	RainbowVoid = "VUOTO ARCOBALENO",
}

-- La chiave è l'id in LuckConfig. Senza evento non si scrive nulla.
local EVENT_NAMES: { [string]: string } = {
	Tailwind = "VENTO A FAVORE!",
	SuperTurbo = "SUPER TURBO!",
	MegaNitro = "MEGA NITRO!",
	CrazyRocket = "RAZZO IMPAZZITO!",
	CosmicPortal = "PORTALE COSMICO!",
	WorldEnd = "FINE DEL MONDO!",
}

local Texts = {
	BURNED_START = "MOTORE BRUCIATO!",
	MISSED_START = "NON SEI PARTITO!",
	EVENT_NAMES = EVENT_NAMES,
	RACE_READY = "Premi al momento giusto e tieni premuto fino al verde!",
	RACE_FINISHED = "TEMPO SCADUTO!",
	REPLAY = "RIGIOCA",
	TEST_DRIVE_FINISHED = "PROVA FINITA",
	ZONE_NAMES = ZONE_NAMES,
}

function Texts.formatDistance(distance: number): string
	return `{math.round(distance)} m`
end

-- Per esempio "1 su 12.093".
function Texts.formatRarity(rarity: number): string
	local digits = string.format("%d", math.floor(rarity))
	local reversed = string.gsub(string.reverse(digits), "(%d%d%d)", "%1.")
	local grouped = string.gsub(string.reverse(reversed), "^%.", "")
	return `1 su {grouped}`
end

function Texts.formatTimeLeft(secondsLeft: number): string
	return string.format("%.1f s", secondsLeft)
end

return Texts

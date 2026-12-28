--!strict
-- Tutti i testi mostrati ai giocatori.

local Types = require("./Types")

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
	DATA_LOADING = "Carico i tuoi dati...",
	DATA_NOT_LOADED = "Non riusciamo a caricare i tuoi dati. Le tue monete sono al sicuro: rientra tra poco!",
	DATA_SESSION_ENDED = "Il gioco è stato aperto da un'altra parte o il server si è chiuso. Rientra per continuare!",
	EVENT_NAMES = EVENT_NAMES,
	NEW_RECORD = "NUOVO RECORD!",
	NEW_LUCKY_RECORD = "NUOVO RECORD FORTUNATO!",
	RACE_READY = "Premi al momento giusto e tieni premuto fino al verde!",
	RACE_FINISHED = "TEMPO SCADUTO!",
	RECORD = "RECORD",
	REPLAY = "RIGIOCA",
	TEST_DRIVE_FINISHED = "PROVA FINITA",
	ZONE_NAMES = ZONE_NAMES,
}

function Texts.formatDistance(distance: number): string
	return `{math.round(distance)} m`
end

-- Il cartello sulla strada.
function Texts.formatRecord(distance: number): string
	return `{Texts.RECORD} {Texts.formatDistance(distance)}`
end

-- Con i punti delle migliaia, per esempio "12.093".
local function formatInteger(value: number): string
	local digits = string.format("%d", math.floor(value))
	local reversed = string.gsub(string.reverse(digits), "(%d%d%d)", "%1.")
	return (string.gsub(string.reverse(reversed), "^%.", ""))
end

-- Per esempio "1 su 12.093".
function Texts.formatRarity(rarity: number): string
	return `1 su {formatInteger(rarity)}`
end

function Texts.formatCoins(coins: number): string
	return `{formatInteger(coins)} monete`
end

-- Da dove vengono le monete di una corsa.
function Texts.formatRewardDetail(reward: Types.RaceReward): string
	local detail = `Distanza +{formatInteger(reward.distanceCoins)}`
	if reward.eventCoins > 0 then
		detail ..= `   Evento raro +{formatInteger(reward.eventCoins)}`
	end
	if reward.recordCoins > 0 then
		detail ..= `   Nuovo record +{formatInteger(reward.recordCoins)}`
	end
	return detail
end

function Texts.formatTimeLeft(secondsLeft: number): string
	return string.format("%.1f s", secondsLeft)
end

return Texts

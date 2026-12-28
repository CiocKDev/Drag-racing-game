--!strict
-- Tutti i testi mostrati ai giocatori.

local Texts = {
	BURNED_START = "MOTORE BRUCIATO!",
	MISSED_START = "NON SEI PARTITO!",
	RACE_READY = "Premi al momento giusto e tieni premuto fino al verde!",
	RACE_FINISHED = "TEMPO SCADUTO!",
	REPLAY = "RIGIOCA",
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

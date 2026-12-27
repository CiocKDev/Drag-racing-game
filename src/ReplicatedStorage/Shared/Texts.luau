--!strict
-- Tutti i testi mostrati ai giocatori.

local Types = require("./Types")

local JUDGMENTS: { [Types.Judgment]: string } = {
	Perfect = "PERFECT!",
	Great = "GREAT!",
	Good = "GOOD!",
	Bad = "BAD!",
}

local Texts = {
	JUDGMENTS = JUDGMENTS,
	BURNED_START = "MOTORE BRUCIATO!",
	MISSED_START = "NON SEI PARTITO!",
	RACE_READY = "Premi al momento giusto e tieni premuto fino al verde!",
	RACE_FINISHED = "TEMPO SCADUTO!",
}

function Texts.formatDistance(distance: number): string
	return `{math.round(distance)} m`
end

function Texts.formatTimeLeft(secondsLeft: number): string
	return string.format("%.1f s", secondsLeft)
end

return Texts

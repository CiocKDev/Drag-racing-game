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
	EARLY_RELEASE = "TROPPO PRESTO! Tieni premuto di nuovo",
	AUTOMATIC_START = "PARTENZA AUTOMATICA",
	RACE_READY = "Tieni premuto e lascia al verde!",
	RACE_FINISHED = "TEMPO SCADUTO!",
}

function Texts.formatDistance(distance: number): string
	return `{math.round(distance)} m`
end

function Texts.formatTimeLeft(secondsLeft: number): string
	return string.format("%.1f s", secondsLeft)
end

return Texts

--!strict
-- L'attrazione di una zona (GDD 6.3): quando parte, dove sta nel paesaggio e come si muove. Le distanze sono
-- in metri di paesaggio, quello di LandscapeMath: così si vede con calma anche passando a migliaia di metri
-- al secondo. Modulo puro: i modelli li muove ZoneAttraction.

local Types = require("./Types")

export type Pose = {
	-- Studs dal centro della strada, dall'asfalto e lungo la strada.
	x: number,
	y: number,
	z: number,
	-- Dove guarda: 0 è avanti, -90 verso destra. Poi quanto alza il muso e quanto si gira sul fianco.
	turnDegrees: number,
	pitchDegrees: number,
	rollDegrees: number,
}

-- Più vicina di questa parte di aheadMeters non parte: l'auto ci passerebbe sotto a metà.
local NEAREST_SHARE = 0.68 -- provvisorio
-- Superata di tanto, è fuori dalla telecamera e sparisce.
local BEHIND_METERS = 250 -- provvisorio
-- Quanta parte del movimento dura uno schizzo.
local JUMP_SHARE = 0.26 -- provvisorio

-- Il salto: una parabola da un lato all'altro della strada, un po' verso chi arriva, girandosi su un fianco.
local LEAP_HALF_SPAN_STUDS = 1150 -- provvisorio
local LEAP_HALF_DEPTH_STUDS = 300 -- provvisorio
local LEAP_TOP_STUDS = 900 -- provvisorio
local LEAP_DROP_STUDS = 1490 -- provvisorio
local LEAP_ROLL_FROM, LEAP_ROLL_TO = -30, 85 -- provvisorio

-- progress va da 0 a 1.
local POSES: { [string]: (progress: number) -> Pose } = {
	Leap = function(progress)
		local side = progress * 2 - 1
		local span = math.sqrt(LEAP_HALF_SPAN_STUDS ^ 2 + LEAP_HALF_DEPTH_STUDS ^ 2)
		local slope = -2 * LEAP_DROP_STUDS * side / span
		local rolled = progress ^ 2 * (3 - 2 * progress)
		return {
			x = side * LEAP_HALF_SPAN_STUDS,
			y = LEAP_TOP_STUDS - LEAP_DROP_STUDS * side * side,
			z = side * LEAP_HALF_DEPTH_STUDS,
			turnDegrees = math.deg(math.atan2(-LEAP_HALF_SPAN_STUDS, -LEAP_HALF_DEPTH_STUDS)),
			pitchDegrees = math.deg(math.atan(slope)),
			rollDegrees = LEAP_ROLL_FROM + (LEAP_ROLL_TO - LEAP_ROLL_FROM) * rolled,
		}
	end,
}

local AttractionMath = {
	BEHIND_METERS = BEHIND_METERS,
}

function AttractionMath.isKnown(motion: string): boolean
	return POSES[motion] ~= nil
end

function AttractionMath.getPose(motion: string, progress: number): Pose
	return POSES[motion](progress)
end

-- Il metro di paesaggio della volta numero place.
function AttractionMath.getMeter(attraction: Types.ZoneAttraction, place: number): number
	return attraction.firstMeter + place * attraction.everyMeters
end

-- A che metro di paesaggio si entra nella zona, perché la prima sia subito alla distanza giusta.
function AttractionMath.getEntryMeter(attraction: Types.ZoneAttraction): number
	local ahead = attraction.aheadMeters
	local place = math.ceil((ahead - attraction.firstMeter) / attraction.everyMeters)
	return AttractionMath.getMeter(attraction, math.max(place, 0)) - ahead
end

-- La prossima volta che si fa in tempo a vedere dal metro di paesaggio landscapeMeter; nil se la zona, di
-- cui mancano remainingMeters, finisce prima.
function AttractionMath.getNextPlace(
	attraction: Types.ZoneAttraction,
	landscapeMeter: number,
	remainingMeters: number
): number?
	local nearest = landscapeMeter + attraction.aheadMeters * NEAREST_SHARE
	local place = math.max(math.ceil((nearest - attraction.firstMeter) / attraction.everyMeters), 0)
	local ahead = AttractionMath.getMeter(attraction, place) - landscapeMeter
	return if ahead <= remainingMeters then place else nil
end

-- A che punto è il movimento e quanto è già svanito ciò che ha lasciato, tutti e due da 0 a 1. Con 1 e 1 è
-- finita.
function AttractionMath.getProgress(
	attraction: Types.ZoneAttraction,
	seconds: number
): (number, number)
	local progress = math.min(seconds / attraction.seconds, 1)
	local faded = math.clamp((seconds - attraction.seconds) / attraction.pauseSeconds, 0, 1)
	return progress, faded
end

-- true nel solo fotogramma in cui il movimento supera moment. last è -1 alla partenza.
function AttractionMath.hasReached(last: number, progress: number, moment: number): boolean
	return last < moment and progress >= moment
end

-- Uno schizzo partito a moment: quanto è lontano da dove è partito e quanto è in alto, da 0 a 1. nil quando
-- non si vede.
function AttractionMath.getJump(progress: number, moment: number): (number?, number)
	local share = (progress - moment) / JUMP_SHARE
	if share <= 0 or share >= 1 then
		return nil, 0
	end
	return share, 4 * share * (1 - share)
end

return AttractionMath

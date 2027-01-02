--!strict
-- L'attrazione di una zona (GDD 6.3): quando parte, a che distanza dall'auto si vede e come si muove.
-- Modulo puro: i modelli li muove ZoneAttraction.

local Types = require("./Types")
local ZoneConfig = require("./ZoneConfig")

export type Pose = {
	-- Studs dal centro della strada, dall'asfalto e lungo la strada.
	x: number,
	y: number,
	z: number,
	-- Dove guarda: 0 è avanti, -90 verso destra. Poi quanto alza il muso.
	turnDegrees: number,
	pitchDegrees: number,
}

-- L'attrazione parte quando l'auto è a questa distanza.
local REACH_STUDS = 1500 -- provvisorio
-- Superata di tanto, è fuori dalla telecamera e sparisce.
local BEHIND_STUDS = 400 -- provvisorio
-- Con keepsPace l'auto non la supera prima di questi secondi, per quanto vada veloce.
local PACE_SECONDS = 3.4 -- provvisorio

-- Il salto: una parabola da un lato all'altro della strada, con il muso sempre nel verso del moto.
local LEAP_HALF_SPAN_STUDS = 330 -- provvisorio
local LEAP_TOP_STUDS = 175 -- provvisorio
local LEAP_DROP_STUDS = 450 -- provvisorio

-- progress va da 0 a 1.
local POSES: { [string]: (progress: number) -> Pose } = {
	Leap = function(progress)
		local side = progress * 2 - 1
		local slope = -2 * LEAP_DROP_STUDS * side / LEAP_HALF_SPAN_STUDS
		return {
			x = side * LEAP_HALF_SPAN_STUDS,
			y = LEAP_TOP_STUDS - LEAP_DROP_STUDS * side * side,
			z = 0,
			turnDegrees = -90,
			pitchDegrees = math.deg(math.atan(slope)),
		}
	end,
}

local AttractionMath = {
	REACH_STUDS = REACH_STUDS,
	BEHIND_STUDS = BEHIND_STUDS,
	PACE_SECONDS = PACE_SECONDS,
}

function AttractionMath.isKnown(motion: string): boolean
	return POSES[motion] ~= nil
end

function AttractionMath.getPose(motion: string, progress: number): Pose
	return POSES[motion](progress)
end

-- I metri della strada in cui sta la volta numero place, da 1 a count.
function AttractionMath.getMeter(
	attraction: Types.ZoneAttraction,
	zoneIndex: number,
	place: number
): number
	return ZoneConfig.getZoneStart(zoneIndex)
		+ attraction.firstMeter
		+ (place - 1) * attraction.everyMeters
end

-- La prossima volta che l'auto non ha ancora superato; nil se in questa zona sono finite.
function AttractionMath.getNextPlace(
	attraction: Types.ZoneAttraction,
	zoneIndex: number,
	distance: number
): number?
	local firstMeter = AttractionMath.getMeter(attraction, zoneIndex, 1)
	local place = math.max(math.floor((distance - firstMeter) / attraction.everyMeters) + 2, 1)
	return if place <= attraction.count then place else nil
end

-- A quanti studs davanti all'auto si mostra, seconds dopo la partenza. realStuds è la distanza vera.
function AttractionMath.getAheadStuds(
	attraction: Types.ZoneAttraction,
	realStuds: number,
	seconds: number
): number
	if not attraction.keepsPace then
		return realStuds
	end
	return math.max(realStuds, REACH_STUDS * (1 - seconds / PACE_SECONDS))
end

-- A che punto è il movimento e quanto è già svanito ciò che ha lasciato, tutti e due da 0 a 1. Finita la
-- pausa ricomincia: chi si ferma lì vicino la vede ripetersi.
function AttractionMath.getProgress(
	attraction: Types.ZoneAttraction,
	seconds: number
): (number, number)
	local cycle = seconds % (attraction.seconds + attraction.pauseSeconds)
	local progress = math.min(cycle / attraction.seconds, 1)
	local faded = math.max(cycle - attraction.seconds, 0) / attraction.pauseSeconds
	return progress, faded
end

-- true nel solo fotogramma in cui il movimento supera moment. last è -1 alla partenza.
function AttractionMath.hasReached(last: number, progress: number, moment: number): boolean
	if progress < last then
		-- È appena ricominciato.
		return progress >= moment
	end
	return last < moment and progress >= moment
end

return AttractionMath

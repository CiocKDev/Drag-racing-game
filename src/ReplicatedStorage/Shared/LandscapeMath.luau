--!strict
-- A che velocità scorre il paesaggio (GDD 6.3). Le auto più forti passano una zona a migliaia di metri al
-- secondo: nemmeno una montagna si farebbe in tempo a vedere. Strada e bordi vanno alla velocità vera; ciò
-- che sta più in là non supera mai TOP_SPEED, come i fondali dei cartoni animati. Modulo puro.

-- Metri al secondo. Fino a EXACT_SPEED il paesaggio sta fermo al suo posto, come nella realtà.
local EXACT_SPEED = 100 -- provvisorio
local TOP_SPEED = 220 -- provvisorio

local LandscapeMath = {
	EXACT_SPEED = EXACT_SPEED,
	TOP_SPEED = TOP_SPEED,
}

-- A che velocità si vede scorrere il paesaggio quando l'auto va a speed. Cresce senza strappi.
function LandscapeMath.getShownSpeed(speed: number): number
	if speed <= EXACT_SPEED then
		return speed
	end
	local range = TOP_SPEED - EXACT_SPEED
	return EXACT_SPEED + range * (1 - math.exp(-(speed - EXACT_SPEED) / range))
end

-- Di quanti metri il paesaggio è scivolato in avanti insieme all'auto, dopo un fotogramma lungo seconds in
-- cui l'auto ha fatto movedMeters. Ad auto lenta o ferma non cambia.
function LandscapeMath.advance(slipMeters: number, movedMeters: number, seconds: number): number
	if seconds <= 0 or movedMeters <= EXACT_SPEED * seconds then
		return slipMeters
	end
	local shownMeters = LandscapeMath.getShownSpeed(movedMeters / seconds) * seconds
	return slipMeters + movedMeters - shownMeters
end

return LandscapeMath

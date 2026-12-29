--!strict
-- Come si muove un'auto mentre va dritta: ruote che girano, saltelli, dondolio e impennata. Modulo puro;
-- è solo aspetto, non cambia la distanza.

local Types = require("./Types")

-- Metri al secondo a cui il movimento di marcia è pieno: sotto è una via di mezzo con quello da fermi.
local FULL_MOTION_SPEED = 40 -- provvisorio
-- Quanto può girare al massimo una ruota in un fotogramma: oltre sembrerebbe ferma o al contrario.
local MAX_WHEEL_STEP = math.rad(50) -- provvisorio
-- Dondolio e saltello hanno ritmi diversi: insieme non si ripetono mai uguali.
local SWAY_RHYTHM = 0.62

-- Per le auto che non ne hanno ancora uno loro.
local STILL: Types.CarMotionStyle = {
	idleShare = 0,
	hopStuds = 0,
	hopsPerSecond = 0,
	swayDegrees = 0,
	launchDegrees = 0,
	launchHops = 0,
	launchSeconds = 0,
}

local CarMotion = {
	STILL = STILL,
	MAX_WHEEL_STEP = MAX_WHEEL_STEP,
}

-- Di quanti radianti gira una ruota mentre l'auto avanza di travelStuds.
function CarMotion.getWheelStep(travelStuds: number, wheelRadius: number): number
	return math.clamp(travelStuds / wheelRadius, -MAX_WHEEL_STEP, MAX_WHEEL_STEP)
end

-- Altezza in studs e inclinazione di lato, in gradi, della carrozzeria sopra le ruote. speed è in metri
-- al secondo.
function CarMotion.getBodyPose(
	style: Types.CarMotionStyle,
	seconds: number,
	speed: number
): (number, number)
	local speedShare = math.clamp(speed / FULL_MOTION_SPEED, 0, 1)
	local strength = style.idleShare + (1 - style.idleShare) * speedShare
	local phase = seconds * style.hopsPerSecond * math.pi
	-- Mai sotto lo zero: la carrozzeria non entra nelle ruote.
	local height = style.hopStuds * strength * math.abs(math.sin(phase))
	local swayDegrees = style.swayDegrees * strength * math.sin(phase * SWAY_RHYTHM)
	return height, swayDegrees
end

-- Gradi di cui si alza il muso launchSeconds dopo la partenza: più balzi, ognuno più basso.
function CarMotion.getLaunchDegrees(style: Types.CarMotionStyle, launchSeconds: number): number
	if launchSeconds < 0 or launchSeconds >= style.launchSeconds then
		return 0
	end
	local progress = launchSeconds / style.launchSeconds
	return style.launchDegrees
		* (1 - progress)
		* math.abs(math.sin(progress * style.launchHops * math.pi))
end

return CarMotion

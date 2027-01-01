--!strict
-- Come si muove un'auto mentre va dritta: ruote che girano, saltelli, dondolio e impennata, più le
-- reazioni a partenza e cambi. Modulo puro; è solo aspetto, non cambia la distanza.

local Types = require("./Types")

-- Metri al secondo a cui il movimento di marcia è pieno: sotto è una via di mezzo con quello da fermi.
local FULL_MOTION_SPEED = 40 -- provvisorio
-- Quanto può girare al massimo una ruota in un fotogramma: oltre sembrerebbe ferma o al contrario.
local MAX_WHEEL_STEP = math.rad(50) -- provvisorio
-- Dondolio e saltello hanno ritmi diversi: insieme non si ripetono mai uguali.
local SWAY_RHYTHM = 0.62

-- In attesa del verde ogni auto trema: poco al minimo, molto a motore carico.
local IDLE_SHARE = 0.3 -- provvisorio
local IDLE_STUDS = 0.16 -- provvisorio
local IDLE_DEGREES = 0.7 -- provvisorio
local IDLE_SHAKES_PER_SECOND = 11 -- provvisorio

-- Impennata della partenza: di quanti gradi si alza il muso.
local WHEELIE_DEGREES: { [Types.ClickQuality]: number } = {
	Miss = 0,
	Good = 7, -- provvisorio
	Perfect = 19, -- provvisorio
}
local WHEELIE_SECONDS = 1.2 -- provvisorio

-- Cambio esatto: l'auto si allunga di questa parte e torna com'era.
local STRETCH_SHARE = 0.24 -- provvisorio
local STRETCH_SECONDS = 0.4 -- provvisorio

-- Cambio sbagliato: la carrozzeria sobbalza e il muso affonda.
local JOLT_STUDS = 0.9 -- provvisorio
local JOLT_DEGREES = 4 -- provvisorio
local JOLT_SECONDS = 0.45 -- provvisorio

-- Motore bruciato: colpi di tosse sempre più deboli.
local COUGH_STUDS = 0.7 -- provvisorio
local COUGH_DEGREES = 3 -- provvisorio
local COUGH_COUNT = 4 -- provvisorio
local COUGH_SECONDS = 1.6 -- provvisorio

-- Ingranaggi che volano via dal cofano, in studs e secondi. Restano accanto all'auto.
local GEAR_COUNT = 3 -- provvisorio
local GEAR_SECONDS = 0.95 -- provvisorio
local GEAR_START_HEIGHT = 2.5 -- provvisorio
local GEAR_RISE_SPEED = 15 -- provvisorio
local GEAR_FALL = 38 -- provvisorio
local GEAR_SIDE_SPEED = 8 -- provvisorio
local GEAR_BACK_SPEED = 7 -- provvisorio
local GEAR_TURNS_PER_SECOND = 2.5 -- provvisorio

-- Fine tempo: il muso affonda mentre l'auto frena e dietro si apre il paracadute.
local BRAKE_DEGREES = 4 -- provvisorio
local BRAKE_POSE_SECONDS = 1.8 -- provvisorio
local PARACHUTE_SECONDS = 2.2 -- provvisorio
-- Parti di quel tempo in cui si apre e in cui si sgonfia.
local PARACHUTE_OPEN_SHARE = 0.15 -- provvisorio
local PARACHUTE_CLOSE_SHARE = 0.2 -- provvisorio
local PARACHUTE_OVERSHOOT = 0.25 -- provvisorio
local PARACHUTE_SWAY_DEGREES = 7 -- provvisorio

-- Chi vince fa un giro su sé stesso.
local VICTORY_TURN_SECONDS = 1.5 -- provvisorio

-- Casse e onde di bassi: a ogni battito si gonfiano di colpo e tornano piano.
local PULSE_SHARE = 0.16 -- provvisorio
local PULSES_PER_SECOND = 2 -- provvisorio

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
	WHEELIE_SECONDS = WHEELIE_SECONDS,
	STRETCH_SECONDS = STRETCH_SECONDS,
	JOLT_SECONDS = JOLT_SECONDS,
	COUGH_SECONDS = COUGH_SECONDS,
	BRAKE_POSE_SECONDS = BRAKE_POSE_SECONDS,
	PARACHUTE_SECONDS = PARACHUTE_SECONDS,
	VICTORY_TURN_SECONDS = VICTORY_TURN_SECONDS,
	MAX_PULSE = 1 + PULSE_SHARE,
	PULSES_PER_SECOND = PULSES_PER_SECOND,
	GEAR_COUNT = GEAR_COUNT,
	GEAR_SECONDS = GEAR_SECONDS,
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

-- Da 0 a 1 mentre passano i secondi di un movimento; nil se non è in corso.
local function getProgress(seconds: number, duration: number): number?
	return if seconds >= 0 and seconds < duration then seconds / duration else nil
end

-- Altezza in studs e gradi del muso di un'auto accesa che aspetta il verde. load va da 0 a 1.
function CarMotion.getIdlePose(seconds: number, load: number): (number, number)
	local strength = IDLE_SHARE + (1 - IDLE_SHARE) * math.clamp(load, 0, 1)
	local phase = seconds * IDLE_SHAKES_PER_SECOND * math.pi
	return IDLE_STUDS * strength * math.abs(math.sin(phase)),
		IDLE_DEGREES * strength * math.sin(phase * SWAY_RHYTHM)
end

-- Gradi dell'impennata: il muso sale di scatto e scende piano.
function CarMotion.getWheelieDegrees(quality: Types.ClickQuality, launchSeconds: number): number
	local progress = getProgress(launchSeconds, WHEELIE_SECONDS)
	return if progress then WHEELIE_DEGREES[quality] * math.sin(progress ^ 0.55 * math.pi) else 0
end

-- Quante volte la sua lunghezza normale è lunga l'auto dopo un cambio esatto.
function CarMotion.getStretch(shiftSeconds: number): number
	local progress = getProgress(shiftSeconds, STRETCH_SECONDS)
	return if progress then 1 + STRETCH_SHARE * math.sin(progress ^ 0.5 * math.pi) else 1
end

-- Altezza in studs e gradi del muso dopo un cambio sbagliato.
function CarMotion.getJoltPose(shiftSeconds: number): (number, number)
	local progress = getProgress(shiftSeconds, JOLT_SECONDS)
	if not progress then
		return 0, 0
	end
	local strength = 1 - progress
	return JOLT_STUDS * strength * math.abs(math.sin(progress * 2 * math.pi)),
		-JOLT_DEGREES * strength * math.sin(progress * 3 * math.pi)
end

-- Altezza in studs e gradi di lato mentre il motore bruciato tossisce.
function CarMotion.getCoughPose(burnedSeconds: number): (number, number)
	local progress = getProgress(burnedSeconds, COUGH_SECONDS)
	if not progress then
		return 0, 0
	end
	local cough = (1 - progress) * math.sin(progress * COUGH_COUNT * math.pi)
	return COUGH_STUDS * math.abs(cough), COUGH_DEGREES * cough
end

-- Gradi del muso mentre l'auto frena: mai sopra lo zero.
function CarMotion.getBrakeDegrees(brakeSeconds: number): number
	local progress = getProgress(brakeSeconds, BRAKE_POSE_SECONDS)
	return if progress then -BRAKE_DEGREES * math.sin(progress ^ 0.5 * math.pi) else 0
end

-- Quanto è aperto il paracadute (0 non c'è, 1 è pieno, poco di più mentre si gonfia di colpo) e di quanti
-- gradi ondeggia.
function CarMotion.getParachutePose(brakeSeconds: number): (number, number)
	local progress = getProgress(brakeSeconds, PARACHUTE_SECONDS)
	if not progress then
		return 0, 0
	end
	local openness = 1
	if progress < PARACHUTE_OPEN_SHARE then
		local opening = progress / PARACHUTE_OPEN_SHARE
		openness = opening * (1 + PARACHUTE_OVERSHOOT * math.sin(opening * math.pi))
	elseif progress > 1 - PARACHUTE_CLOSE_SHARE then
		openness = (1 - progress) / PARACHUTE_CLOSE_SHARE
	end
	return openness, PARACHUTE_SWAY_DEGREES * math.sin(progress * 5 * math.pi)
end

-- Quante volte la sua misura è grande un pezzo che pulsa. phase è il suo ritardo in parti di battito, da
-- 0 a 1.
function CarMotion.getPulse(seconds: number, phase: number): number
	local progress = (seconds * PULSES_PER_SECOND - phase) % 1
	return 1 + PULSE_SHARE * (1 - progress) ^ 2
end

-- Radianti di cui è girata l'auto che ha vinto: un giro intero, piano all'inizio e alla fine.
function CarMotion.getVictoryTurn(victorySeconds: number): number
	local progress = getProgress(victorySeconds, VICTORY_TURN_SECONDS)
	return if progress then 2 * math.pi * progress ^ 2 * (3 - 2 * progress) else 0
end

-- Dove si trova un ingranaggio, in studs dal centro dell'auto a terra, e di quanti radianti è girato.
-- index va da 1 a GEAR_COUNT.
function CarMotion.getGearPose(index: number, seconds: number): (number, number, number, number)
	-- Uno a sinistra, uno in mezzo, uno a destra; quello in mezzo sale di più.
	local side = (index - (GEAR_COUNT + 1) / 2) / math.max((GEAR_COUNT - 1) / 2, 1)
	local riseSpeed = GEAR_RISE_SPEED * (1.2 - 0.3 * math.abs(side))
	local height = GEAR_START_HEIGHT + riseSpeed * seconds - GEAR_FALL * seconds ^ 2 / 2
	return side * GEAR_SIDE_SPEED * seconds,
		math.max(height, 0),
		GEAR_BACK_SPEED * seconds,
		seconds * GEAR_TURNS_PER_SECOND * 2 * math.pi
end

return CarMotion

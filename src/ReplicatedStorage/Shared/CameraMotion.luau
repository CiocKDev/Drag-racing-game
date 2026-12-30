--!strict
-- Dove sta la telecamera in ogni momento della corsa. Modulo puro: elapsedSeconds sono i secondi dal
-- verde, negativi prima.

local CameraConfig = require("./CameraConfig")
local RaceConfig = require("./RaceConfig")
local RaceMath = require("./RaceMath")
local Types = require("./Types")

local LIGHTS_SECONDS = -RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS

local CameraMotion = {}

local function smooth(value: number): number
	local share = math.clamp(value, 0, 1)
	return share ^ 2 * (3 - 2 * share)
end

function CameraMotion.mix(
	from: Types.CameraShot,
	to: Types.CameraShot,
	share: number
): Types.CameraShot
	local function lerp(fromValue: number, toValue: number): number
		return fromValue + (toValue - fromValue) * share
	end
	return {
		x = lerp(from.x, to.x),
		y = lerp(from.y, to.y),
		z = lerp(from.z, to.z),
		lookX = lerp(from.lookX, to.lookX),
		lookY = lerp(from.lookY, to.lookY),
		lookZ = lerp(from.lookZ, to.lookZ),
	}
end

-- Da 0 a 1 quanto è avanti il volo sulla mappa; nil quando è finito.
function CameraMotion.getFlightShare(elapsedSeconds: number): number?
	local seconds = elapsedSeconds - LIGHTS_SECONDS + RaceConfig.READY_SECONDS
	if seconds >= CameraConfig.FLIGHT_SECONDS then
		return nil
	end
	return smooth(seconds / CameraConfig.FLIGHT_SECONDS)
end

-- Il volo, rispetto all'inizio della mappa.
function CameraMotion.getFlightShot(share: number, mapStuds: number): Types.CameraShot
	local z = 40 - mapStuds * share
	return {
		x = 0,
		y = CameraConfig.FLIGHT_HEIGHT,
		z = z,
		lookX = 0,
		lookY = 0,
		lookZ = z - 90,
	}
end

-- Il giro, rispetto al centro delle auto. Dopo la prima luce resta fermo dov'è arrivato.
function CameraMotion.getOrbitShot(elapsedSeconds: number): Types.CameraShot
	local orbitSeconds = RaceConfig.READY_SECONDS - CameraConfig.FLIGHT_SECONDS
	local share = smooth(1 + (elapsedSeconds - LIGHTS_SECONDS) / orbitSeconds)
	local startDegrees = CameraConfig.ORBIT_START_DEGREES
	local angle = math.rad(startDegrees + (CameraConfig.ORBIT_END_DEGREES - startDegrees) * share)
	return {
		x = math.sin(angle) * CameraConfig.ORBIT_RADIUS,
		y = CameraConfig.ORBIT_HEIGHT,
		z = math.cos(angle) * CameraConfig.ORBIT_RADIUS,
		lookX = 0,
		lookY = 2,
		lookZ = 0,
	}
end

-- Da 0 a 1: quanto si è passati dal giro all'inquadratura bassa del semaforo.
function CameraMotion.getLowShare(elapsedSeconds: number): number
	return smooth((elapsedSeconds - LIGHTS_SECONDS) / CameraConfig.LOW_BLEND_SECONDS)
end

-- L'inquadratura che segue l'auto, dal semaforo all'arresto. side, 1 o -1, è il lato da cui la si
-- guarda quando si ferma.
function CameraMotion.getCarShot(
	elapsedSeconds: number,
	finishSeconds: number,
	stopSeconds: number,
	side: number
): Types.CameraShot
	local launch = elapsedSeconds / CameraConfig.LAUNCH_SECONDS
	local shot = CameraMotion.mix(CameraConfig.LOW, CameraConfig.CHASE, smooth(launch))
	if launch < 1 then
		local shake = CameraConfig.LOW_SHAKE_STUDS * (1 - math.max(launch, 0))
		shot.x += math.sin(elapsedSeconds * 47) * shake
		shot.y += math.sin(elapsedSeconds * 61) * shake
		shot.z += math.sin(math.pi * math.max(launch, 0)) * CameraConfig.LAUNCH_LAG_STUDS
	end
	local blendSeconds = CameraConfig.STOP_BLEND_SECONDS
	local stopEnd = stopSeconds + CameraConfig.STOP_HOLD_SECONDS
	local stopShare = math.min(
		smooth((elapsedSeconds - finishSeconds) / blendSeconds),
		1 - smooth((elapsedSeconds - stopEnd) / blendSeconds)
	)
	if stopShare > 0 then
		local stopShot = table.clone(CameraConfig.STOP)
		stopShot.x *= side
		shot = CameraMotion.mix(shot, stopShot, stopShare)
	end
	return shot
end

-- Sale, resta e torna a zero prima di duration.
local function getPulse(seconds: number, duration: number, easeSeconds: number): number
	return smooth(math.min(seconds, duration - seconds) / easeSeconds)
end

-- Quanto si è in alto, da 0 a 1, e se è lo zoom grande sulla mappa. È sempre 0 vicino a una zona verde:
-- quello breve sta tra un cambio e la zona successiva, quello grande aspetta che i cambi siano finiti.
function CameraMotion.getZoom(run: Types.Run, elapsedSeconds: number): (number, boolean)
	if RaceMath.canShift(run) then
		local zoomGear = math.ceil(#run.car.gearSeconds / 2) + 1
		local greenStart = RaceMath.getGreenZone(run)
		if run.gear ~= zoomGear or not greenStart then
			return 0, false
		end
		local duration = math.min(
			greenStart * RaceMath.getGearSeconds(run) - CameraConfig.ZOOM_MARGIN_SECONDS,
			CameraConfig.ZOOM_SECONDS
		)
		if duration < CameraConfig.ZOOM_MIN_SECONDS then
			return 0, false
		end
		local seconds = elapsedSeconds - run.gearStartSeconds
		return getPulse(seconds, duration, CameraConfig.ZOOM_EASE_SECONDS), false
	end
	local startSeconds = RaceConfig.DURATION_SECONDS - CameraConfig.MAP_START_BEFORE_FINISH_SECONDS
	local duration = CameraConfig.MAP_START_BEFORE_FINISH_SECONDS
		- CameraConfig.MAP_END_BEFORE_FINISH_SECONDS
	return getPulse(elapsedSeconds - startSeconds, duration, CameraConfig.MAP_EASE_SECONDS), true
end

-- Da dietro, a height studs di altezza, con dentro tutto ciò che sta tra nearZ e farZ. Si corre verso
-- -Z: nearZ è il più grande.
local function getFrameShot(
	nearZ: number,
	farZ: number,
	height: number,
	behind: number,
	-- Gradi in più verso il basso: ciò che si guarda sale sullo schermo.
	tiltDegrees: number
): Types.CameraShot
	local spread = nearZ - farZ
	-- Si guarda a metà tra l'angolo del punto più vicino e quello del più lontano.
	local pitch = (math.atan(height / behind) + math.atan(height / (behind + spread))) / 2
		+ math.rad(tiltDegrees)
	return {
		x = 0,
		y = height,
		z = nearZ + behind,
		lookX = 0,
		lookY = 0,
		lookZ = nearZ + behind - height / math.tan(pitch),
	}
end

-- Lo zoom breve: tutte le auto, da nearZ a farZ, sotto le passerelle.
function CameraMotion.getZoomShot(nearZ: number, farZ: number): Types.CameraShot
	return getFrameShot(nearZ, farZ, CameraConfig.ZOOM_HEIGHT, CameraConfig.ZOOM_BEHIND_STUDS, 0)
end

-- Tutta la mappa in miniatura, rispetto al suo inizio.
function CameraMotion.getMapShot(mapStuds: number): Types.CameraShot
	local tilt = CameraConfig.MAP_TILT_DEGREES
	return getFrameShot(0, -mapStuds, 20 + 0.24 * mapStuds, 25 + 0.12 * mapStuds, tilt)
end

return CameraMotion

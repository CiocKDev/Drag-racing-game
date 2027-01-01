--!strict
-- Dove sta la telecamera in ogni momento della corsa. Modulo puro: elapsedSeconds sono i secondi dal
-- verde, negativi prima.

local CameraConfig = require("./CameraConfig")
local RaceConfig = require("./RaceConfig")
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

-- Il giro, rispetto al centro delle auto. Dopo la prima luce resta fermo dov'è arrivato.
function CameraMotion.getOrbitShot(elapsedSeconds: number): Types.CameraShot
	local share = smooth(1 + (elapsedSeconds - LIGHTS_SECONDS) / RaceConfig.READY_SECONDS)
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
-- guarda quando si ferma; cover, da 0 a 1, quanto la copre un'auto accanto.
function CameraMotion.getCarShot(
	elapsedSeconds: number,
	finishSeconds: number,
	stopSeconds: number,
	side: number,
	cover: number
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
		stopShot.y += CameraConfig.STOP_LIFT_STUDS * cover
		shot = CameraMotion.mix(shot, stopShot, stopShare)
	end
	return shot
end

-- Il primo piano del momento fortuna sopra un'inquadratura già pronta. closeShare e hoodShare vengono da
-- LuckMotion.getCameraShares; side e cover sono quelli di getCarShot.
function CameraMotion.addLuckShot(
	shot: Types.CameraShot,
	closeShare: number,
	hoodShare: number,
	side: number,
	cover: number
): Types.CameraShot
	if closeShare <= 0 then
		return shot
	end
	local luckShot = CameraMotion.mix(CameraConfig.CLOSE, CameraConfig.HOOD, hoodShare)
	luckShot.x *= side
	luckShot.y += CameraConfig.STOP_LIFT_STUDS * cover
	return CameraMotion.mix(shot, luckShot, closeShare)
end

-- L'inquadratura mentre un evento molto raro sposta l'auto: la accompagna senza perderla.
function CameraMotion.followPose(shot: Types.CameraShot, pose: Types.LuckPose): Types.CameraShot
	local follow, look = CameraConfig.POSE_FOLLOW_SHARE, CameraConfig.POSE_LOOK_SHARE
	return {
		x = shot.x + pose.side * follow,
		y = shot.y + pose.lift + pose.height * follow,
		z = shot.z,
		lookX = shot.lookX + pose.side * look,
		lookY = shot.lookY + pose.lift + pose.height * look,
		lookZ = shot.lookZ,
	}
end

-- Da 0 a 1: quanto un'altra auto copre quella che si guarda di lato. offsetX e offsetZ dicono dov'è
-- l'altra rispetto a questa.
function CameraMotion.getStopCover(side: number, offsetX: number, offsetZ: number): number
	if offsetX * side <= 0 then
		return 0
	end
	local clear = CameraConfig.STOP_CLEAR_STUDS
	return smooth((clear - math.abs(offsetZ)) / (clear - CameraConfig.STOP_BLOCKED_STUDS))
end

return CameraMotion

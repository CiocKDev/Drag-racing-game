--!strict
-- Come si muovono gli elementi animati ai lati della strada. Modulo puro. Nei modelli di
-- Assets/ZoneModules l'attributo Motion di un pezzo, o di un gruppo di pezzi, dice quale movimento fa.

export type Pose = {
	-- Spostamento in studs, nel verso del pezzo.
	x: number,
	y: number,
	-- Rotazione attorno all'asse verticale e inclinazione di lato, in gradi.
	turnDegrees: number,
	tiltDegrees: number,
}

local HOP_STUDS = 1.8 -- provvisorio
local HOP_SECONDS = 0.55 -- provvisorio
local SPIN_SECONDS = 6 -- provvisorio
local SWING_DEGREES = 4 -- provvisorio
local SWING_SECONDS = 5 -- provvisorio
local TURN_DEGREES = 14 -- provvisorio
local TURN_SECONDS = 16 -- provvisorio
-- Il treno arriva da un lato, attraversa e sparisce dall'altro.
local GLIDE_STUDS = 900 -- provvisorio
local GLIDE_SECONDS = 7 -- provvisorio
local ROLL_SECONDS = 2.5 -- provvisorio
-- La lancetta sale piano e scende di colpo, come un motore che cambia marcia.
local REV_DEGREES = 55 -- provvisorio
local REV_SECONDS = 1.8 -- provvisorio
local REV_RISE_SHARE = 0.75 -- provvisorio
local BOB_STUDS = 2 -- provvisorio
local BOB_SECONDS = 3 -- provvisorio
-- Le onde: vanno verso riva, tornano indietro e intanto si abbassano.
local SURGE_STUDS = 9 -- provvisorio
local SURGE_DROP_STUDS = 4 -- provvisorio
local SURGE_SECONDS = 4.5 -- provvisorio
-- Gli spruzzi: un salto, poi restano sott'acqua fino al prossimo.
local SPLASH_STUDS = 14 -- provvisorio
local SPLASH_SECONDS = 2.8 -- provvisorio
local SPLASH_JUMP_SHARE = 0.55 -- provvisorio
-- I gabbiani in cerchio.
local SOAR_STUDS = 5 -- provvisorio
local SOAR_SECONDS = 11 -- provvisorio
-- I giganti che nuotano nel cielo lontano: lenti e larghi, altrimenti da laggiù sembrano fermi.
local DRIFT_STUDS = 70 -- provvisorio
local DRIFT_DEGREES = 5 -- provvisorio
local DRIFT_SECONDS = 9 -- provvisorio
-- Le insegne che lampeggiano: quanto dura un giro e per quale parte del giro sono spente.
local BLINK_SECONDS = 1.6 -- provvisorio
local BLINK_OFF_SHARE = 0.3 -- provvisorio

local function getWave(turns: number): number
	return math.sin(turns * 2 * math.pi)
end

-- phase va da 0 a 1: sfasa due elementi uguali.
local POSES: { [string]: (seconds: number, phase: number) -> Pose } = {
	-- I tifosi che saltano.
	Hop = function(seconds, phase)
		local height = math.abs(getWave(seconds / HOP_SECONDS / 2 + phase)) * HOP_STUDS
		return { x = 0, y = height, turnDegrees = 0, tiltDegrees = 0 }
	end,
	Spin = function(seconds, phase)
		local turnDegrees = (seconds / SPIN_SECONDS + phase) % 1 * 360
		return { x = 0, y = 0, turnDegrees = turnDegrees, tiltDegrees = 0 }
	end,
	-- Le ruote viste di faccia, come le turbine.
	Roll = function(seconds, phase)
		local tiltDegrees = -(seconds / ROLL_SECONDS + phase) % 1 * 360
		return { x = 0, y = 0, turnDegrees = 0, tiltDegrees = tiltDegrees }
	end,
	Rev = function(seconds, phase)
		local progress = (seconds / REV_SECONDS + phase) % 1
		local rise = if progress < REV_RISE_SHARE
			then progress / REV_RISE_SHARE
			else (1 - progress) / (1 - REV_RISE_SHARE)
		return { x = 0, y = 0, turnDegrees = 0, tiltDegrees = (rise * 2 - 1) * REV_DEGREES }
	end,
	Bob = function(seconds, phase)
		local height = (getWave(seconds / BOB_SECONDS + phase) + 1) / 2 * BOB_STUDS
		return { x = 0, y = height, turnDegrees = 0, tiltDegrees = 0 }
	end,
	Surge = function(seconds, phase)
		local turns = seconds / SURGE_SECONDS + phase
		local drop = (getWave(turns + 0.25) - 1) / 2 * SURGE_DROP_STUDS
		return { x = getWave(turns) * SURGE_STUDS, y = drop, turnDegrees = 0, tiltDegrees = 0 }
	end,
	Splash = function(seconds, phase)
		local jump = math.min((seconds / SPLASH_SECONDS + phase) % 1 / SPLASH_JUMP_SHARE, 1)
		local height = 4 * jump * (1 - jump) * SPLASH_STUDS
		return { x = 0, y = height, turnDegrees = 0, tiltDegrees = 0 }
	end,
	Soar = function(seconds, phase)
		local turns = seconds / SOAR_SECONDS + phase
		-- Due saliscendi per giro.
		local height = getWave(turns * 2) * SOAR_STUDS
		return { x = 0, y = height, turnDegrees = turns % 1 * 360, tiltDegrees = 0 }
	end,
	-- Ciò che è appeso.
	Swing = function(seconds, phase)
		local tiltDegrees = getWave(seconds / SWING_SECONDS + phase) * SWING_DEGREES
		return { x = 0, y = 0, turnDegrees = 0, tiltDegrees = tiltDegrees }
	end,
	Drift = function(seconds, phase)
		local turns = seconds / DRIFT_SECONDS + phase
		local tiltDegrees = getWave(turns + 0.25) * DRIFT_DEGREES
		return {
			x = 0,
			y = getWave(turns) * DRIFT_STUDS,
			turnDegrees = 0,
			tiltDegrees = tiltDegrees,
		}
	end,
	-- I bracci delle gru.
	Turn = function(seconds, phase)
		local turnDegrees = getWave(seconds / TURN_SECONDS + phase) * TURN_DEGREES
		return { x = 0, y = 0, turnDegrees = turnDegrees, tiltDegrees = 0 }
	end,
	Glide = function(seconds, phase)
		local progress = (seconds / GLIDE_SECONDS + phase) % 1
		return { x = (progress - 0.5) * GLIDE_STUDS, y = 0, turnDegrees = 0, tiltDegrees = 0 }
	end,
}

local SceneryMotion = {
	-- Non sposta nulla: accende e spegne.
	BLINK = "Blink",
}

function SceneryMotion.isKnown(motion: string): boolean
	return motion == SceneryMotion.BLINK or POSES[motion] ~= nil
end

function SceneryMotion.getPose(motion: string, seconds: number, phase: number): Pose
	return POSES[motion](seconds, phase)
end

function SceneryMotion.isLit(seconds: number, phase: number): boolean
	return (seconds / BLINK_SECONDS + phase) % 1 >= BLINK_OFF_SHARE
end

return SceneryMotion

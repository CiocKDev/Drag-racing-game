-- Controlla che gli zoom non disturbino i click e che le inquadrature contengano ciò che devono.

local CameraConfig = require("../src/ReplicatedStorage/Shared/CameraConfig")
local CameraMotion = require("../src/ReplicatedStorage/Shared/CameraMotion")
local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local FeedbackConfig = require("../src/ReplicatedStorage/Shared/FeedbackConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local START = { rarity = 500, hasStarted = true, isBurned = false }
local LIGHTS_SECONDS = -RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS
-- Quanto prima della zona verde la vista deve essere già tornata normale.
local CLEAR_SECONDS = 0.35

-- Una corsa fotogramma per fotogramma. errors sono i secondi di errore di ogni click; false = nessun
-- click, la marcia cambia da sola.
local function play(car, errors: { any }, onFrame: (run: any, seconds: number) -> ())
	local run = RaceMath.newRun(car, START)
	for frame = 0, math.ceil(RaceConfig.DURATION_SECONDS * 60) do
		local seconds = frame / 60
		RaceMath.advance(run, seconds)
		local shiftError = errors[run.gear]
		if RaceMath.canShift(run) and shiftError then
			local clickSeconds = run.gearStartSeconds
				+ RaceMath.getGearSeconds(run)
				- RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
				+ shiftError
			if seconds >= clickSeconds then
				RaceMath.shift(run, seconds, 0)
			end
		end
		onFrame(run, seconds)
	end
end

-- Ogni combinazione di click in anticipo, giusti, in ritardo e mancati.
local function forEachPlan(gearCount: number, check: (errors: { any }) -> ())
	local choices = { -0.3, 0, 0.3, false } :: { any }
	for number = 0, (#choices) ^ gearCount - 1 do
		local errors = {}
		local left = number
		for gear = 1, gearCount do
			errors[gear] = choices[left % #choices + 1]
			left //= #choices
		end
		check(errors)
	end
end

-- Gradi tra il centro dell'inquadratura e un punto della strada, in verticale.
local function getDegreesFromCenter(shot, z: number): number
	local toPoint = math.atan2(shot.y, shot.z - z)
	local toCenter = math.atan2(shot.y - shot.lookY, shot.z - shot.lookZ)
	return math.abs(math.deg(toPoint - toCenter))
end

return {
	["nessuno zoom si sovrappone a una zona verde, con qualsiasi auto"] = function()
		-- Conta solo la durata delle marce: le auto con gli stessi tempi fanno la stessa corsa.
		local checked: { [string]: boolean } = {}
		for _, car in CarConfig.CAR_LIST do
			local key = table.concat(car.gearSeconds, " ")
			if checked[key] then
				continue
			end
			checked[key] = true
			forEachPlan(#car.gearSeconds, function(errors)
				play(car, errors, function(run, seconds)
					local zoom, isFinal = CameraMotion.getZoom(run, seconds)
					if zoom == 0 then
						return
					end
					assert(isFinal ~= RaceMath.canShift(run), "zoom sbagliato")
					local zoneStart = RaceMath.getGreenZone(run)
					if zoneStart then
						local greenAt = run.gearStartSeconds
							+ zoneStart * RaceMath.getGearSeconds(run)
						assert(seconds < greenAt - CLEAR_SECONDS, `{car.id}: zoom a {seconds}`)
					end
				end)
			end)
		end
	end,

	["in ogni corsa si vedono per intero lo zoom breve e quello grande"] = function()
		for _, car in CarConfig.CAR_LIST do
			local best = { [true] = 0, [false] = 0 }
			local errors = table.create(#car.gearSeconds, 0)
			play(car, errors, function(run, seconds)
				local zoom, isFinal = CameraMotion.getZoom(run, seconds)
				best[isFinal] = math.max(best[isFinal], zoom)
			end)
			assert(best[true] == 1 and best[false] == 1, car.id)
		end
	end,

	["lo zoom contiene tutte le auto e tutta la mappa, con un margine"] = function()
		local limit = FeedbackConfig.FIELD_OF_VIEW_DEGREES / 2 - 4
		local mapStuds = CameraConfig.MAP_ZONE_STUDS * #ZoneConfig.ZONES
		local function check(shot, spread: number, halfWidth: number)
			assert(getDegreesFromCenter(shot, 0) < limit, `vicino, {spread}`)
			assert(getDegreesFromCenter(shot, -spread) < limit, `lontano, {spread}`)
			-- Anche i lati, su uno schermo 4:3.
			local nearest = math.sqrt(shot.y ^ 2 + shot.z ^ 2)
			assert(halfWidth / nearest < math.tan(math.rad(limit)) * 4 / 3, `lati, {spread}`)
		end
		local halfRoad = RaceConfig.LANE_COUNT * RaceConfig.LANE_WIDTH_STUDS / 2
		for _, spread in { 0, 30, 300, CameraConfig.ZOOM_MAX_SPREAD_STUDS } do
			local shot = CameraMotion.getZoomShot(0, -spread)
			check(shot, spread, halfRoad)
			assert(shot.y < 40, "sopra i 40 studs le passerelle coprono le auto")
		end
		check(CameraMotion.getMapShot(mapStuds), mapStuds, 25)
	end,

	["la presentazione finisce alla prima luce e il semaforo si vede dal basso"] = function()
		local startSeconds = LIGHTS_SECONDS - RaceConfig.READY_SECONDS
		assert(CameraMotion.getFlightShare(-math.huge) == 0)
		assert(CameraMotion.getFlightShare(startSeconds) == 0)
		assert(CameraMotion.getFlightShare(LIGHTS_SECONDS) == nil)
		assert(CameraMotion.getLowShare(LIGHTS_SECONDS) == 0)
		local readyAt = LIGHTS_SECONDS + CameraConfig.LOW_BLEND_SECONDS
		assert(CameraMotion.getLowShare(readyAt) == 1)
		local shot = CameraMotion.getCarShot(-0.5, 15, 17, 1)
		assert(math.abs(shot.y - CameraConfig.LOW.y) < 0.2 and shot.y > 1.5)
	end,

	["l'auto si segue senza scatti dal semaforo all'arresto"] = function()
		for _, side in { -1, 1 } do
			local last = CameraMotion.getCarShot(-1, 15, 17, side)
			for step = 1, 22 * 60 do
				local shot = CameraMotion.getCarShot(-1 + step / 60, 15, 17, side)
				for _, key in { "x", "y", "z", "lookX", "lookY", "lookZ" } do
					assert(math.abs(shot[key] - last[key]) < 1.5, `{key} a {step / 60 - 1}`)
				end
				last = shot
			end
			local stopShot = CameraMotion.getCarShot(17, 15, 17, side)
			assert(math.abs(stopShot.x - side * CameraConfig.STOP.x) < 0.01)
			-- Alla fine si torna dietro, dove si vede la festa.
			assert(math.abs(last.x) < 0.01 and math.abs(last.z - CameraConfig.CHASE.z) < 0.01)
		end
	end,
}

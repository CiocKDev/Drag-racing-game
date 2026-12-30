-- Controlla che la telecamera non disturbi i click e che si veda ciò che serve.

local CameraConfig = require("../src/ReplicatedStorage/Shared/CameraConfig")
local CameraMotion = require("../src/ReplicatedStorage/Shared/CameraMotion")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")

local LIGHTS_SECONDS = -RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS

return {
	["la presentazione finisce alla prima luce e il semaforo si vede dal basso"] = function()
		-- Finché il server non dice quando è il verde il giro aspetta fermo, già vicino alle auto.
		local first = CameraMotion.getOrbitShot(-math.huge)
		local start = CameraMotion.getOrbitShot(LIGHTS_SECONDS - RaceConfig.READY_SECONDS)
		assert(math.abs(first.x - start.x) < 0.01 and math.abs(first.z - start.z) < 0.01)
		assert(math.abs(first.x) <= CameraConfig.ORBIT_RADIUS and first.y < 15)
		assert(CameraMotion.getLowShare(LIGHTS_SECONDS) == 0)
		local readyAt = LIGHTS_SECONDS + CameraConfig.LOW_BLEND_SECONDS
		assert(CameraMotion.getLowShare(readyAt) == 1)
		local shot = CameraMotion.getCarShot(-0.5, 15, 17, 1, 0)
		assert(math.abs(shot.y - CameraConfig.LOW.y) < 0.2 and shot.y > 1.5)
	end,

	["finché si può cliccare la telecamera resta dietro l'auto"] = function()
		for step = math.ceil(CameraConfig.LAUNCH_SECONDS * 10), RaceConfig.DURATION_SECONDS * 10 do
			local shot = CameraMotion.getCarShot(step / 10, 15, 17, 1, 1)
			for key, value in CameraConfig.CHASE do
				assert(math.abs(shot[key] - value) < 0.01, `{key} a {step / 10}`)
			end
		end
	end,

	["all'arresto si sale solo se c'è un'auto tra la telecamera e la propria"] = function()
		assert(CameraMotion.getStopCover(1, 14, 0) == 1)
		assert(CameraMotion.getStopCover(-1, -14, 5) == 1)
		assert(CameraMotion.getStopCover(1, -14, 0) == 0)
		assert(CameraMotion.getStopCover(1, 14, 100) == 0)
		-- La propria auto non copre sé stessa.
		assert(CameraMotion.getStopCover(1, 0, 0) == 0)
	end,

	["l'auto si segue senza scatti dal semaforo all'arresto"] = function()
		for _, side in { -1, 1 } do
			local last = CameraMotion.getCarShot(-1, 15, 17, side, 0)
			for step = 1, 22 * 60 do
				local shot = CameraMotion.getCarShot(-1 + step / 60, 15, 17, side, 0)
				for _, key in { "x", "y", "z", "lookX", "lookY", "lookZ" } do
					assert(math.abs(shot[key] - last[key]) < 1.5, `{key} a {step / 60 - 1}`)
				end
				last = shot
			end
			local stopShot = CameraMotion.getCarShot(17, 15, 17, side, 0)
			assert(math.abs(stopShot.x - side * CameraConfig.STOP.x) < 0.01)
			local coveredShot = CameraMotion.getCarShot(17, 15, 17, side, 1)
			assert(coveredShot.y > stopShot.y + 5, "un'auto accanto copre la vista")
			-- Alla fine si torna dietro, dove si vede la festa.
			assert(math.abs(last.x) < 0.01 and math.abs(last.z - CameraConfig.CHASE.z) < 0.01)
		end
	end,
}

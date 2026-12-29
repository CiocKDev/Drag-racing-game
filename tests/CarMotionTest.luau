-- Controlla il movimento delle auto: ruote, saltelli e impennata.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local CarMotion = require("../src/ReplicatedStorage/Shared/CarMotion")

local RUSTY = CarConfig.CARS.Rusty.motion

return {
	["la ruota rotola senza slittare e alle alte velocità non sembra girare al contrario"] = function()
		assert(math.abs(CarMotion.getWheelStep(0.6, 1.2) - 0.5) < 1e-9)
		assert(CarMotion.getWheelStep(0, 1.2) == 0)
		assert(CarMotion.getWheelStep(500, 1.2) == CarMotion.MAX_WHEEL_STEP)
		assert(CarMotion.MAX_WHEEL_STEP < math.pi / 2)
	end,

	["la carrozzeria non affonda mai e in marcia si muove più che da ferma"] = function()
		for _, car in CarConfig.CAR_LIST do
			local style = car.motion
			local highestIdle, highestDriving = 0, 0
			for step = 0, 400 do
				local seconds = step / 40
				local idleHeight = CarMotion.getBodyPose(style, seconds, 0)
				local height, swayDegrees = CarMotion.getBodyPose(style, seconds, 5000)
				assert(idleHeight >= 0 and height >= 0, car.id)
				assert(height <= style.hopStuds, car.id)
				assert(math.abs(swayDegrees) <= style.swayDegrees, car.id)
				highestIdle = math.max(highestIdle, idleHeight)
				highestDriving = math.max(highestDriving, height)
			end
			assert(style.hopStuds == 0 or highestDriving > highestIdle, car.id)
		end
	end,

	["Rusty ha un movimento suo, anche da ferma"] = function()
		assert(RUSTY ~= CarMotion.STILL)
		assert(RUSTY.idleShare > 0 and RUSTY.hopStuds > 0 and RUSTY.launchDegrees > 0)
	end,

	["alla partenza il muso si alza, non va mai sotto e torna giù"] = function()
		assert(CarMotion.getLaunchDegrees(RUSTY, 0) == 0)
		assert(CarMotion.getLaunchDegrees(RUSTY, RUSTY.launchSeconds) == 0)
		assert(CarMotion.getLaunchDegrees(RUSTY, math.huge) == 0)
		assert(CarMotion.getLaunchDegrees(CarMotion.STILL, 0) == 0)
		local highest = 0
		for step = 0, 100 do
			local degrees = CarMotion.getLaunchDegrees(RUSTY, RUSTY.launchSeconds * step / 100)
			assert(degrees >= 0 and degrees <= RUSTY.launchDegrees)
			highest = math.max(highest, degrees)
		end
		assert(highest > RUSTY.launchDegrees / 2)
	end,
}

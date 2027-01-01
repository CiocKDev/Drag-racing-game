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

	["Bubble rimbalza più in alto di tutte e Bassline molleggia a tempo con le casse"] = function()
		local bubble, bassline = CarConfig.CARS.Bubble.motion, CarConfig.CARS.Bassline.motion
		assert(bubble.hopStuds > RUSTY.hopStuds and bubble.hopStuds > bassline.hopStuds)
		assert(bassline.hopsPerSecond == CarMotion.PULSES_PER_SECOND)
	end,

	["le casse si gonfiano a ogni battito, mai oltre il massimo né sotto la loro misura"] = function()
		local beat = 1 / CarMotion.PULSES_PER_SECOND
		assert(CarMotion.getPulse(0, 0) == CarMotion.MAX_PULSE)
		assert(CarMotion.getPulse(beat * 0.9, 0) < 1.01)
		-- Un'onda in ritardo si gonfia quando tocca a lei.
		assert(math.abs(CarMotion.getPulse(beat * 0.25, 0.25) - CarMotion.MAX_PULSE) < 1e-9)
		for step = 0, 100 do
			local pulse = CarMotion.getPulse(step / 37, 0.4)
			assert(pulse >= 1 and pulse <= CarMotion.MAX_PULSE)
		end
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

	["in attesa ogni auto trema, di più a motore carico, senza affondare"] = function()
		local calmest, wildest = 0, 0
		for step = 0, 200 do
			local calm = CarMotion.getIdlePose(step / 60, 0)
			local wild = CarMotion.getIdlePose(step / 60, 1)
			assert(calm >= 0 and wild >= calm)
			calmest, wildest = math.max(calmest, calm), math.max(wildest, wild)
		end
		assert(calmest > 0 and wildest > calmest)
	end,

	["solo una partenza precisa impenna, e il muso torna sempre giù"] = function()
		local half = CarMotion.WHEELIE_SECONDS / 3
		assert(CarMotion.getWheelieDegrees("Miss", half) == 0)
		local good = CarMotion.getWheelieDegrees("Good", half)
		assert(good > 0 and CarMotion.getWheelieDegrees("Perfect", half) > good)
		for step = 0, 50 do
			local seconds = CarMotion.WHEELIE_SECONDS * step / 50
			assert(CarMotion.getWheelieDegrees("Perfect", seconds) >= 0)
		end
		assert(CarMotion.getWheelieDegrees("Perfect", CarMotion.WHEELIE_SECONDS) == 0)
		assert(CarMotion.getWheelieDegrees("Perfect", math.huge) == 0)
	end,

	["allungo, sobbalzo e tosse partono e finiscono con l'auto normale"] = function()
		assert(CarMotion.getStretch(CarMotion.STRETCH_SECONDS / 4) > 1.1)
		assert(CarMotion.getStretch(0) == 1)
		assert(CarMotion.getStretch(CarMotion.STRETCH_SECONDS) == 1)
		assert(CarMotion.getStretch(math.huge) == 1)
		for getPose, duration in
			{
				[CarMotion.getJoltPose] = CarMotion.JOLT_SECONDS,
				[CarMotion.getCoughPose] = CarMotion.COUGH_SECONDS,
			}
		do
			local highest = 0
			for step = 0, 50 do
				local height = getPose(duration * step / 50)
				assert(height >= 0, "la carrozzeria affonda")
				highest = math.max(highest, height)
			end
			assert(highest > 0.3)
			for _, seconds in { 0, duration, math.huge } do
				local height, degrees = getPose(seconds)
				assert(height == 0 and degrees == 0)
			end
		end
	end,

	["il paracadute si apre di colpo, resta pieno e si sgonfia"] = function()
		local seconds = CarMotion.PARACHUTE_SECONDS
		assert(CarMotion.getParachutePose(0) == 0)
		assert(CarMotion.getParachutePose(seconds / 2) == 1)
		assert(CarMotion.getParachutePose(seconds) == 0)
		assert(CarMotion.getParachutePose(math.huge) == 0)
		for step = 0, 100 do
			local openness = CarMotion.getParachutePose(seconds * step / 100)
			assert(openness >= 0 and openness < 1.3)
		end
	end,

	["frenando il muso affonda e torna su"] = function()
		assert(CarMotion.getBrakeDegrees(CarMotion.BRAKE_POSE_SECONDS / 4) < -1)
		for step = 0, 50 do
			local degrees = CarMotion.getBrakeDegrees(CarMotion.BRAKE_POSE_SECONDS * step / 50)
			assert(degrees <= 0 and degrees > -10)
		end
		assert(CarMotion.getBrakeDegrees(CarMotion.BRAKE_POSE_SECONDS) == 0)
		assert(CarMotion.getBrakeDegrees(math.huge) == 0)
	end,

	["chi vince fa un giro intero e torna dritto"] = function()
		local previous = 0
		for step = 0, 99 do
			local turn = CarMotion.getVictoryTurn(CarMotion.VICTORY_TURN_SECONDS * step / 100)
			assert(turn >= previous)
			previous = turn
		end
		assert(previous > 1.99 * math.pi and previous < 2 * math.pi)
		assert(CarMotion.getVictoryTurn(CarMotion.VICTORY_TURN_SECONDS) == 0)
		assert(CarMotion.getVictoryTurn(math.huge) == 0)
	end,

	["gli ingranaggi volano separati, non finiscono sottoterra e restano vicini all'auto"] = function()
		for index = 1, CarMotion.GEAR_COUNT do
			local highest = 0
			for step = 0, 50 do
				local x, y, z = CarMotion.getGearPose(index, CarMotion.GEAR_SECONDS * step / 50)
				assert(y >= 0 and math.abs(x) < 12 and z >= 0 and z < 12)
				highest = math.max(highest, y)
			end
			assert(highest > 4)
		end
		local left = CarMotion.getGearPose(1, 0.5)
		local right = CarMotion.getGearPose(CarMotion.GEAR_COUNT, 0.5)
		assert(left < 0 and right > 0)
	end,
}

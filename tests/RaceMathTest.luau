-- Controlla partenza, distanza e semaforo.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")

local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
local IDEAL_HOLD = RaceConfig.IDEAL_HOLD_SECONDS
local LIGHTS_SECONDS = RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS

local function runToEnd(startResult): number
	local run = RaceMath.newRun(car, startResult)
	RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
	return run.distance
end

local function runWithFrames(startResult, getFrameSeconds: () -> number): number
	local run = RaceMath.newRun(car, startResult)
	local elapsedSeconds = 0
	while elapsedSeconds < RaceConfig.DURATION_SECONDS do
		elapsedSeconds += getFrameSeconds()
		RaceMath.advance(run, elapsedSeconds)
	end
	return run.distance
end

return {
	["ogni auto ha id uguale alla chiave e potenziale positivo"] = function()
		assert(car, "manca l'auto iniziale")
		for id, data in CarConfig.CARS do
			assert(data.id == id, `{id} ha id {data.id}`)
			assert(data.potential > 0, `{id} non ha potenziale`)
		end
	end,

	["stessa distanza con FPS diversi"] = function()
		for _, holdSeconds in { IDEAL_HOLD, IDEAL_HOLD - 0.123, 0.1 } do
			local startResult = RaceMath.judgeStart(holdSeconds)
			local expected = runToEnd(startResult)
			for _, fps in { 7, 24, 30, 59.94, 60, 144, 240 } do
				local distance = runWithFrames(startResult, function()
					return 1 / fps
				end)
				assert(distance == expected, `{fps} FPS: {distance} invece di {expected}`)
			end
			local random = 1
			local irregular = runWithFrames(startResult, function()
				random = (random * 73) % 101
				return random / 1000
			end)
			assert(irregular == expected, "FPS irregolari danno un'altra distanza")
		end
	end,

	["una partenza perfetta raggiunge il potenziale"] = function()
		local distance = runToEnd(RaceMath.judgeStart(IDEAL_HOLD))
		assert(math.abs(distance - car.potential) < 1e-6, `arriva a {distance}`)
	end,

	["più ci si allontana dalla carica ideale, meno si va lontano"] = function()
		for _, sign in { -1, 1 } do
			local previousDistance = math.huge
			for centiseconds = 0, 100, 1 do
				local holdSeconds = IDEAL_HOLD + sign * centiseconds / 100
				local distance = runToEnd(RaceMath.judgeStart(holdSeconds))
				assert(distance <= previousDistance, `con {holdSeconds} s va più lontano`)
				previousDistance = distance
			end
			assert(previousDistance < car.potential)
		end
	end,

	["i giudizi seguono la carica del motore"] = function()
		for _, sign in { -1, 1 } do
			for judgment, window in RaceConfig.HOLD_WINDOWS do
				local startResult = RaceMath.judgeStart(IDEAL_HOLD + sign * (window - 0.001))
				assert(startResult.judgment == judgment, `{window}: {startResult.judgment}`)
				assert(startResult.hasStarted)
			end
		end
	end,

	["caricare troppo poco è più lento ma si parte"] = function()
		local startResult = RaceMath.judgeStart(0.1)
		assert(startResult.judgment == "Bad" and startResult.hasStarted)
		local distance = runToEnd(startResult)
		assert(distance > 0 and distance < car.potential)
	end,

	["caricare troppo brucia il motore e vale 0 metri"] = function()
		local startResult = RaceMath.judgeStart(RaceConfig.BURN_HOLD_SECONDS)
		assert(startResult.isBurned and not startResult.hasStarted)
		assert(runToEnd(startResult) == 0)
	end,

	["chi non tiene premuto al verde non parte"] = function()
		local startResult = RaceMath.getMissedStart()
		assert(not startResult.hasStarted and not startResult.isBurned)
		assert(runToEnd(startResult) == 0)
	end,

	["il motore si brucia solo oltre la zona buona e dentro il semaforo"] = function()
		local lastGood = IDEAL_HOLD + RaceConfig.HOLD_WINDOWS.Good
		assert(lastGood < RaceConfig.BURN_HOLD_SECONDS, "si brucia dentro la zona buona")
		assert(RaceConfig.BURN_HOLD_SECONDS < LIGHTS_SECONDS, "non ci si può bruciare")
	end,

	["il momento ideale non coincide con una luce"] = function()
		local intervals = IDEAL_HOLD / RaceConfig.LIGHT_INTERVAL_SECONDS
		assert(math.abs(intervals - math.round(intervals)) > 0.2, "basta seguire il semaforo")
	end,

	["la distanza non cambia dopo lo scadere"] = function()
		local run = RaceMath.newRun(car, RaceMath.judgeStart(IDEAL_HOLD))
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
		local finalDistance = run.distance
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS + 100)
		assert(run.distance == finalDistance)
	end,

	["l'auto disegnata non torna mai indietro e poi si ferma"] = function()
		local run = RaceMath.newRun(car, RaceMath.judgeStart(IDEAL_HOLD - 0.1))
		local previousDistance = 0
		local stopSeconds = RaceConfig.DURATION_SECONDS + RaceConfig.BRAKE_SECONDS
		for frame = 0, math.ceil((stopSeconds + 1) * 144) do
			local elapsedSeconds = frame / 144
			RaceMath.advance(run, elapsedSeconds)
			local distance = RaceMath.getVisualDistance(run, elapsedSeconds)
			assert(distance >= previousDistance - 1e-6, `torna indietro a {elapsedSeconds} s`)
			previousDistance = distance
		end
		assert(previousDistance == RaceMath.getVisualDistance(run, stopSeconds))
		assert(previousDistance < RaceConfig.ROAD_LENGTH, "la strada è troppo corta")
	end,

	["le luci gialle si accendono a ritmo costante"] = function()
		local interval = RaceConfig.LIGHT_INTERVAL_SECONDS
		local count = RaceConfig.YELLOW_LIGHT_COUNT
		assert(RaceMath.getLitYellowCount((count + 0.5) * interval) == 0)
		for index = 1, count do
			local secondsToGreen = (count - index + 0.5) * interval
			assert(RaceMath.getLitYellowCount(secondsToGreen) == index)
		end
	end,

	["la strada è centrata e si corre verso -Z"] = function()
		assert(RaceMath.getRoadZ(0) == -RaceMath.getRoadZ(RaceConfig.ROAD_LENGTH))
		assert(RaceMath.getRoadZ(0) > RaceMath.getRoadZ(1))
	end,
}

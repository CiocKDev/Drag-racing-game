-- Controlla partenza, distanza e semaforo.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")

local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
local IDEAL_HOLD = RaceConfig.IDEAL_HOLD_SECONDS

-- Partenza con la carica ideale, lasciata offsetSeconds dopo il verde.
local function judgeRelease(offsetSeconds: number)
	return assert(RaceMath.judgeStart(IDEAL_HOLD, offsetSeconds), "carica persa")
end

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
		for _, offset in { 0, 0.123, 0.7 } do
			local startResult = judgeRelease(offset)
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
		local distance = runToEnd(judgeRelease(0))
		assert(math.abs(distance - car.potential) < 1e-6, `arriva a {distance}`)
	end,

	["lasciare più tardi porta meno lontano"] = function()
		local previousDistance = math.huge
		for centiseconds = 0, 300, 2 do
			local distance = runToEnd(judgeRelease(centiseconds / 100))
			assert(distance < previousDistance, `a {centiseconds} centesimi non cala`)
			previousDistance = distance
		end
	end,

	["i giudizi seguono la carica del motore"] = function()
		local windows = RaceConfig.HOLD_WINDOWS
		for _, sign in { -1, 1 } do
			for judgment, window in windows do
				local holdSeconds = IDEAL_HOLD + sign * (window - 0.001)
				local startResult = assert(RaceMath.judgeStart(holdSeconds, 0))
				assert(startResult.judgment == judgment, `{holdSeconds}: {startResult.judgment}`)
			end
		end
	end,

	["caricare troppo poco è più lento"] = function()
		local startResult = assert(RaceMath.judgeStart(0.1, 0))
		assert(startResult.judgment == "Bad" and not startResult.isBurned)
		local distance = runToEnd(startResult)
		assert(distance > 0 and distance < runToEnd(judgeRelease(0)))
	end,

	["una carica giusta ma lasciata tardi non è Perfect"] = function()
		assert(judgeRelease(RaceConfig.RELEASE_WINDOWS.Perfect + 0.01).judgment == "Great")
		assert(judgeRelease(RaceConfig.RELEASE_WINDOWS.Good + 0.01).judgment == "Bad")
	end,

	["caricare troppo brucia il motore e vale 0 metri"] = function()
		for _, offset in { -1, 0, 1 } do
			local startResult = assert(RaceMath.judgeStart(RaceConfig.BURN_HOLD_SECONDS, offset))
			assert(startResult.isBurned)
			assert(runToEnd(startResult) == 0)
		end
	end,

	["lasciare prima del verde perde la carica, con una piccola tolleranza"] = function()
		assert(RaceMath.judgeStart(IDEAL_HOLD, -RaceConfig.EARLY_RELEASE_SECONDS - 0.01) == nil)
		local startResult = judgeRelease(-RaceConfig.EARLY_RELEASE_SECONDS + 0.01)
		assert(startResult.judgment ~= "Perfect", "un rilascio in anticipo non è Perfect")
		assert(startResult.departDelay == 0, "si muove prima del verde")
	end,

	["il motore si brucia solo oltre la zona buona"] = function()
		local lastGood = IDEAL_HOLD + RaceConfig.HOLD_WINDOWS.Good
		assert(lastGood < RaceConfig.BURN_HOLD_SECONDS, "si brucia dentro la zona buona")
	end,

	["senza premere l'auto parte da sola e la corsa finisce"] = function()
		local startResult = RaceMath.getAutomaticStart()
		local run = RaceMath.newRun(car, startResult)
		RaceMath.advance(run, startResult.departDelay)
		assert(run.distance < 0.01, "si muove prima della partenza automatica")
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
		local finalDistance = run.distance
		assert(finalDistance > 0, "non è mai partita")
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS + 100)
		assert(run.distance == finalDistance, "la distanza cambia dopo lo scadere")
	end,

	["l'auto disegnata non torna mai indietro e poi si ferma"] = function()
		local run = RaceMath.newRun(car, judgeRelease(0.1))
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

-- Controlla partenza, distanza e semaforo.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")

local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
local IDEAL_HOLD = RaceConfig.IDEAL_HOLD_SECONDS
local LIGHTS_SECONDS = RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS

local function startWithRarity(rarity: number)
	return { rarity = rarity, hasStarted = true, isBurned = false }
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
		for _, rarity in { 2, 734.5, RaceConfig.MAX_CLICK_RARITY } do
			local startResult = startWithRarity(rarity)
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

	["una rarità di riferimento raggiunge il potenziale"] = function()
		local distance = runToEnd(startWithRarity(RaceConfig.RARITY_AT_POTENTIAL))
		assert(math.abs(distance - car.potential) < 1e-6, `arriva a {distance}`)
	end,

	["più la rarità è alta, più si va lontano"] = function()
		local previousDistance = 0
		for exponent = 1, 24 do
			local distance = runToEnd(startWithRarity(10 ^ (exponent / 2)))
			assert(distance > previousDistance, `10^{exponent / 2} non va più lontano`)
			previousDistance = distance
		end
	end,

	["a parità di fortuna, più si è vicini al momento esatto più la rarità è alta"] = function()
		for _, sign in { -1, 1 } do
			local previousRarity = math.huge
			for centiseconds = 0, 39 do
				local holdSeconds = IDEAL_HOLD + sign * centiseconds / 100
				local rarity = RaceMath.judgeStart(holdSeconds, 0.5).rarity
				assert(rarity < previousRarity, `con {holdSeconds} s non cala`)
				previousRarity = rarity
			end
		end
	end,

	["una partenza imprecisa può avere una fortuna enorme"] = function()
		local luckyRarity = RaceMath.judgeStart(0.2, 0.9999).rarity
		assert(luckyRarity > RaceMath.judgeStart(IDEAL_HOLD, 0.5).rarity)
	end,

	["i numeri comuni restano piccoli e quelli rari sono enormi"] = function()
		assert(
			RaceMath.judgeStart(0.1, 0.5).rarity < 10,
			"un click sbagliato dà un numero troppo alto"
		)
		assert(RaceMath.judgeStart(IDEAL_HOLD, 0.5).rarity > 100000)
		assert(RaceMath.judgeStart(IDEAL_HOLD, 0.999).rarity > 1000000000)
	end,

	["la rarità parte da 1 su 2 e i click non arrivano a FINE DEL MONDO"] = function()
		assert(RaceMath.judgeStart(0, 0).rarity == 2)
		assert(RaceMath.judgeStart(IDEAL_HOLD, 1 - 2 ^ -53).rarity < 1000000000000)
	end,

	["i colori delle rarità sono in ordine e coprono tutto"] = function()
		local previousRarity = 0
		for _, tier in RaceConfig.RARITY_TIERS do
			assert(tier.minRarity > previousRarity)
			previousRarity = tier.minRarity
		end
		assert(RaceConfig.RARITY_TIERS[1].minRarity == RaceConfig.MIN_RARITY)
	end,

	["la rarità si scrive con i punti delle migliaia"] = function()
		assert(Texts.formatRarity(2) == "1 su 2")
		assert(Texts.formatRarity(123.9) == "1 su 123")
		assert(Texts.formatRarity(12093.4) == "1 su 12.093")
		assert(Texts.formatRarity(1000000000000) == "1 su 1.000.000.000.000")
	end,

	["caricare troppo brucia il motore e vale 0 metri"] = function()
		local startResult = RaceMath.judgeStart(RaceConfig.BURN_HOLD_SECONDS, 0.9999)
		assert(startResult.isBurned and not startResult.hasStarted)
		assert(runToEnd(startResult) == 0)
	end,

	["chi non tiene premuto al verde non parte"] = function()
		local startResult = RaceMath.getMissedStart()
		assert(not startResult.hasStarted and not startResult.isBurned)
		assert(runToEnd(startResult) == 0)
	end,

	["il motore si brucia solo oltre la zona utile e dentro il semaforo"] = function()
		local lastUseful = IDEAL_HOLD + RaceConfig.HOLD_RANGE_SECONDS
		assert(lastUseful <= RaceConfig.BURN_HOLD_SECONDS, "si brucia dentro la zona utile")
		assert(RaceConfig.BURN_HOLD_SECONDS < LIGHTS_SECONDS, "non ci si può bruciare")
	end,

	["il momento ideale non coincide con una luce"] = function()
		local intervals = IDEAL_HOLD / RaceConfig.LIGHT_INTERVAL_SECONDS
		assert(math.abs(intervals - math.round(intervals)) > 0.2, "basta seguire il semaforo")
	end,

	["la distanza non cambia dopo lo scadere"] = function()
		local run = RaceMath.newRun(car, startWithRarity(500))
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
		local finalDistance = run.distance
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS + 100)
		assert(run.distance == finalDistance)
	end,

	["l'auto disegnata non torna mai indietro e poi si ferma"] = function()
		local run = RaceMath.newRun(car, startWithRarity(RaceConfig.MAX_CLICK_RARITY))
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

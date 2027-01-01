-- Controlla partenza, cambi marcia, distanza e semaforo.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
local IDEAL_HOLD = RaceConfig.IDEAL_HOLD_SECONDS
local LIGHTS_SECONDS = RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS

local function startWithRarity(rarity: number)
	return { rarity = rarity, hasStarted = true, isBurned = false }
end

-- Auto senza cambi: la rarità resta quella della partenza.
local gearlessCar = {
	id = "Gearless",
	potential = car.potential,
	baseSpeedKmh = car.baseSpeedKmh,
	startSpeedKmh = car.startSpeedKmh,
	shiftSpeedKmh = car.shiftSpeedKmh,
	tier = 4,
	gearSeconds = {},
	colorHex = "",
}

-- Corsa intera con lo stesso errore a ogni cambio, positivo se in ritardo.
local function runWithShifts(shiftCar, startResult, errorSeconds: number, getLuck: () -> number)
	local run = RaceMath.newRun(shiftCar, startResult)
	for _ in shiftCar.gearSeconds do
		local idealSeconds = RaceMath.getGearSeconds(run)
			- RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
		local clickSeconds = run.gearStartSeconds + idealSeconds + errorSeconds
		assert(RaceMath.shift(run, clickSeconds, getLuck()), "click rifiutato")
	end
	RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
	return run
end

-- Clicca appena il blocco lo permette, finché ci sono marce.
local function runWithSpam(startResult, getLuck: () -> number)
	local run = RaceMath.newRun(car, startResult)
	local elapsedSeconds = 0
	while elapsedSeconds < RaceConfig.DURATION_SECONDS do
		elapsedSeconds += 0.03
		RaceMath.shift(run, elapsedSeconds, getLuck())
	end
	return run
end

-- Generatore ripetibile: i test danno sempre lo stesso esito.
local function createRandom(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

local function noLuck(): number
	return 0
end

local function runToEnd(startResult): number
	local run = RaceMath.newRun(gearlessCar, startResult)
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
	["nemmeno una corsa impossibile supera la fine della strada"] = function()
		local car = CarConfig.CAR_LIST[#CarConfig.CAR_LIST]
		local lastStop = ZoneConfig.LAST_STOP_METER
		for _, event in { LuckConfig.WORLD_END, LuckConfig.EVENTS[1], LuckConfig.EVENTS[6] } do
			local farthest = RaceMath.getEventDistance(event, car, 1e15, 1e9, 0.999)
			assert(event == LuckConfig.WORLD_END or farthest == lastStop, event.id)
			assert(farthest <= lastStop, event.id)
		end
	end,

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
			-- Senza click: comprende anche i cambi automatici.
			local expected = runWithFrames(startResult, function()
				return RaceConfig.DURATION_SECONDS
			end)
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
		assert(RaceMath.judgeStart(IDEAL_HOLD, 0.5).rarity > 5000)
		assert(RaceMath.judgeStart(IDEAL_HOLD, 0.999).rarity > 100000000)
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

	["ogni auto ha marce sempre più lunghe e tempo per finirle"] = function()
		for id, data in CarConfig.CARS do
			local previousSeconds = 0
			for _, gearSeconds in data.gearSeconds do
				assert(gearSeconds > previousSeconds, `{id}: una marcia alta non è più lunga`)
				previousSeconds = gearSeconds
			end
			assert(previousSeconds > 0, `{id} non ha marce`)
			local firstIdeal = data.gearSeconds[1] - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
			assert(firstIdeal - RaceConfig.SHIFT_RANGE_SECONDS > RaceConfig.CLICK_LOCKOUT_SECONDS)
		end
	end,

	["si cambia fino a circa 3 secondi dalla fine, mai più tardi"] = function()
		local latest = RaceConfig.DURATION_SECONDS - RaceConfig.LAST_SHIFT_BEFORE_FINISH_SECONDS
		for id, data in CarConfig.CARS do
			local run = RaceMath.newRun(data, startWithRarity(500))
			assert(math.abs(RaceMath.getLastAutoShiftSeconds(run) - latest) < 1e-6, id)
			local precise = runWithShifts(data, startWithRarity(500), 0, noLuck)
			local lastShift = precise.gearStartSeconds
			assert(lastShift > latest - 1 and lastShift <= latest, `{id}: {lastShift} s`)
			-- Chi è in ritardo ha marce più corte, ma sempre con il tempo di cliccare bene.
			for _ in data.gearSeconds do
				local zoneStart = RaceMath.getGreenZone(run)
				assert(zoneStart and zoneStart > 0.4, id)
				local autoSeconds = RaceMath.getGearSeconds(run) + RaceConfig.LIMITER_SECONDS
				RaceMath.advance(run, run.gearStartSeconds + autoSeconds + 1e-9)
			end
			assert(not RaceMath.canShift(run) and run.gearStartSeconds <= latest + 1e-6)
		end
	end,

	["dopo l'ultimo cambio i giri salgono piano da dov'erano, sotto il limitatore"] = function()
		for _, errorSeconds in { -0.2, 0, 0.5 } do
			local run = RaceMath.newRun(car, startWithRarity(500))
			local before = 0
			for _ in car.gearSeconds do
				local ideal = RaceMath.getGearSeconds(run)
					- RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
				local clickSeconds = run.gearStartSeconds + ideal + errorSeconds
				before = RaceMath.getRevs(run, clickSeconds)
				assert(RaceMath.shift(run, clickSeconds, 0))
			end
			local held = RaceMath.getRevs(run, run.gearStartSeconds)
			assert(held == math.min(before, RaceConfig.MAX_FINAL_START_REVS) and held > 0.5)
			-- Anche se un evento raro finisce tardi.
			local previous, previousGain = held, math.huge
			for seconds = 1, 12 do
				local revs = RaceMath.getRevs(run, run.gearStartSeconds + seconds)
				local gain = revs - previous
				assert(gain > 0 and gain < previousGain and revs < 1)
				previous, previousGain = revs, gain
			end
		end
	end,

	["preciso batte mediocre, che batte sbagliato"] = function()
		for _, luck in { 0, 0.5, 0.9, 0.95 } do
			local function getLuck(): number
				return luck
			end
			local start = startWithRarity(5000)
			for _, sign in { -1, 1 } do
				local precise = runWithShifts(car, start, sign * 0.03, getLuck)
				local average = runWithShifts(car, start, sign * 0.12, getLuck)
				local wrong = runWithShifts(car, start, sign * 0.3, getLuck)
				assert(precise.rarity > average.rarity and average.rarity > wrong.rarity)
				assert(precise.distance > average.distance and average.distance > wrong.distance)
			end
		end
	end,

	["dentro la zona verde la rarità sale, fuori scende"] = function()
		local gearSeconds = car.gearSeconds[1]
		local zoneStart, zoneEnd = RaceMath.getGreenZone(RaceMath.newRun(car, startWithRarity(500)))
		assert(zoneStart and zoneEnd and zoneStart > 0.5 and zoneEnd < 1)
		local function getRarityAt(revs: number): number
			local run = RaceMath.newRun(car, startWithRarity(500))
			assert(RaceMath.shift(run, revs * gearSeconds, 0))
			return run.rarity
		end
		assert(getRarityAt(zoneStart + 0.002) > 500 and getRarityAt(zoneEnd - 0.002) > 500)
		assert(getRarityAt(zoneStart - 0.002) < 500 and getRarityAt(zoneEnd + 0.002) < 500)
	end,

	["un cambio azzeccato stringe la zona verde dopo, uno sbagliato la allarga un po'"] = function()
		-- Larghezza in secondi della zona verde dopo questi cambi: true è azzeccato.
		local function getZoneSeconds(shifts: { boolean }): number
			local run = RaceMath.newRun(car, startWithRarity(500))
			for _, isHit in shifts do
				local ideal = RaceMath.getGearSeconds(run)
					- RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
				local errorSeconds = if isHit then 0 else 0.3
				assert(RaceMath.shift(run, run.gearStartSeconds + ideal + errorSeconds, 0))
			end
			local zoneStart, zoneEnd = RaceMath.getGreenZone(run)
			assert(zoneStart and zoneEnd and zoneStart > 0 and zoneEnd < 1)
			return (zoneEnd - zoneStart) * RaceMath.getGearSeconds(run)
		end
		local first = getZoneSeconds({})
		local afterHit = getZoneSeconds({ true })
		local afterMiss = getZoneSeconds({ false })
		assert(afterHit < first and first < afterMiss)
		assert(
			first - afterHit > afterMiss - first,
			"sbagliare aiuta più di quanto pesi azzeccare"
		)
		assert(getZoneSeconds({ true, true }) < afterHit)
		local afterHitThenMiss = getZoneSeconds({ true, false })
		assert(afterHitThenMiss > afterHit and afterHitThenMiss < first)
		-- Sbagliare ancora non allarga all'infinito.
		local limit = first * RaceConfig.MAX_SHIFT_EASE + 1e-9
		assert(getZoneSeconds({ false, false, false }) <= limit)
		-- Anche l'ultima zona, dopo soli cambi azzeccati, resta cliccabile da una persona.
		local shifts = table.create(#car.gearSeconds - 1, true)
		assert(getZoneSeconds(shifts) > 0.06, `troppo stretta: {getZoneSeconds(shifts)} s`)
	end,

	["chi sbaglia tutto trova una zona verde sempre più larga"] = function()
		local run = RaceMath.newRun(car, startWithRarity(500))
		local previous = 0
		for gear = 1, 4 do
			local zoneStart, zoneEnd = RaceMath.getGreenZone(run)
			assert(zoneStart and zoneEnd and zoneStart > 0.5 and zoneEnd < 1)
			-- Conta la larghezza sulla barra, che è quella che si vede.
			local zoneWidth = zoneEnd - zoneStart
			assert(zoneWidth > previous, `non cresce nella marcia {gear}`)
			previous = zoneWidth
			RaceMath.shift(run, run.gearStartSeconds + 0.3, 0)
		end
	end,

	["un click è perfetto al centro, buono nel verde, sbagliato fuori"] = function()
		local function getQuality(zoneShare: number): string
			local run = RaceMath.newRun(car, startWithRarity(500))
			local zoneStart, zoneEnd = RaceMath.getGreenZone(run)
			assert(zoneStart and zoneEnd)
			local revs = zoneStart + (zoneEnd - zoneStart) * zoneShare
			local replayed = table.clone(run)
			assert(RaceMath.shift(run, revs * car.gearSeconds[1], 0))
			assert(RaceMath.replayShift(replayed, revs * car.gearSeconds[1], nil))
			assert(run.lastShiftQuality == replayed.lastShiftQuality, "client e server diversi")
			return run.lastShiftQuality
		end
		local perfectHalf = RaceConfig.PERFECT_ZONE_SHARE / 2
		assert(getQuality(0.5) == "Perfect" and getQuality(0.5 + perfectHalf - 0.01) == "Perfect")
		assert(getQuality(0.5 - perfectHalf - 0.01) == "Good" and getQuality(0.99) == "Good")
		assert(getQuality(-0.02) == "Miss" and getQuality(1.02) == "Miss")
	end,

	["anche la partenza è perfetta, buona o sbagliata"] = function()
		assert(RaceMath.getStartQuality(IDEAL_HOLD) == "Perfect")
		assert(RaceMath.getStartQuality(IDEAL_HOLD - 0.1) == "Good")
		assert(RaceMath.getStartQuality(0.3) == "Miss")
	end,

	["sbagliare apposta un cambio non conviene mai"] = function()
		math.randomseed(4)
		-- Mediana della rarità finale di chi sbaglia apposta i cambi da firstMissed a lastMissed (0: nessuno).
		local function getMedian(
			firstMissed: number,
			lastMissed: number,
			skillSeconds: number
		): number
			local rarities = {}
			for index = 1, 4001 do
				local run = RaceMath.newRun(car, startWithRarity(5000))
				for gear in car.gearSeconds do
					local ideal = RaceMath.getGearSeconds(run)
						- RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
					local errorSeconds = if gear >= firstMissed and gear <= lastMissed
						then 0.3
						else (math.random() + math.random() - 1) * 2.45 * skillSeconds
					RaceMath.shift(run, run.gearStartSeconds + ideal + errorSeconds, math.random())
				end
				rarities[index] = run.rarity
			end
			table.sort(rarities)
			return rarities[2001]
		end
		for _, skillSeconds in { 0.04, 0.08, 0.12 } do
			local honest = getMedian(0, 0, skillSeconds)
			for gear = 1, #car.gearSeconds do
				assert(
					getMedian(gear, gear, skillSeconds) < honest,
					`{skillSeconds} s, marcia {gear}`
				)
				-- Né sbagliare i primi per allargare la zona verde degli altri.
				assert(getMedian(1, gear, skillSeconds) < honest, `{skillSeconds} s, prime {gear}`)
			end
		end
	end,

	["la velocità segue la rarità"] = function()
		local function getTargetSpeed(errorSeconds: number): (number, number)
			local run = RaceMath.newRun(car, startWithRarity(500))
			local before = run.targetSpeed
			local ideal = car.gearSeconds[1] - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
			RaceMath.shift(run, ideal + errorSeconds, 0)
			return before, run.targetSpeed
		end
		local before, after = getTargetSpeed(0)
		assert(after > before, "un click esatto non accelera")
		before, after = getTargetSpeed(-0.3)
		assert(after < before, "un click sbagliato non rallenta")
	end,

	["la distanza dipende solo dall'ultima rarità"] = function()
		local getLuck = createRandom(11)
		for _, startRarity in { 2, 5000, RaceConfig.MAX_CLICK_RARITY } do
			for _, errorSeconds in { 0, 0.1, 0.35 } do
				local start = startWithRarity(startRarity)
				local run = runWithShifts(car, start, errorSeconds, getLuck)
				local expected = RaceMath.getRarityDistance(car, run.rarity)
				-- Se la rarità crolla dopo tanta strada l'auto smette di spingere, ma non torna indietro.
				local hasOvershot = run.targetSpeed == 0 and run.distance > expected
				assert(
					hasOvershot or math.abs(run.distance - expected) < 1e-6,
					`{run.distance}, non {expected}`
				)
				assert(
					errorSeconds > 0.1 or not hasOvershot,
					"una corsa buona ha già finito la strada"
				)
			end
		end
	end,

	["la rarità resta tra 1 su 2 e il tetto dei click"] = function()
		assert(runWithShifts(car, startWithRarity(2), 0.4, noLuck).rarity == 2)
		local best = runWithShifts(car, startWithRarity(RaceConfig.MAX_CLICK_RARITY), 0, function()
			return 1 - 2 ^ -53
		end)
		assert(best.rarity < 1000000000000)
	end,

	["senza click le marce cambiano da sole e la rarità scende"] = function()
		local run = RaceMath.newRun(car, startWithRarity(5000))
		local autoShiftSeconds = car.gearSeconds[1] + RaceConfig.LIMITER_SECONDS
		RaceMath.advance(run, autoShiftSeconds - 0.01)
		assert(run.gear == 1 and RaceMath.getRevs(run, autoShiftSeconds - 0.01) == 1)
		RaceMath.advance(run, autoShiftSeconds)
		assert(run.gear == 2 and run.rarity < 5000)
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
		assert(run.gear == #car.gearSeconds + 1)
	end,

	["dopo ogni cambio c'è un blocco e dopo l'ultimo non si clicca più"] = function()
		local run = RaceMath.newRun(car, startWithRarity(500))
		assert(RaceMath.shift(run, 1.5, 0))
		assert(not RaceMath.shift(run, 1.5 + RaceConfig.CLICK_LOCKOUT_SECONDS - 0.01, 0))
		assert(run.gear == 2)
		run = runWithShifts(car, startWithRarity(500), 0, noLuck)
		assert(not RaceMath.canShift(run) and RaceMath.getGreenZone(run) == nil)
		assert(not RaceMath.shift(run, RaceConfig.DURATION_SECONDS - 1, 0.9999))
	end,

	["chi non parte non cambia marcia"] = function()
		local run = RaceMath.newRun(car, RaceMath.getMissedStart())
		assert(not RaceMath.shift(run, 1.5, 0.9999))
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
		assert(run.gear == 1 and run.distance == 0)
	end,

	["cliccare a raffica rende meno che giocare male a tempo"] = function()
		local start = startWithRarity(5000)
		assert(runWithSpam(start, noLuck).rarity < runWithShifts(car, start, 0.2, noLuck).rarity)
		local spamRandom, badRandom = createRandom(21), createRandom(22)
		local spamTotal, badTotal = 0, 0
		for _ = 1, 3000 do
			spamTotal += runWithSpam(start, spamRandom).distance
			badTotal += runWithShifts(car, start, 0.2, badRandom).distance
		end
		assert(spamTotal < badTotal, `raffica {spamTotal / 3000}, male {badTotal / 3000}`)
	end,

	["la scala delle rarità è la stessa con poche o molte marce"] = function()
		local function getSpread(shiftCount: number): (number, number)
			local gearSeconds = table.create(shiftCount, 1.2)
			local testCar = {
				id = "Test",
				potential = 600,
				baseSpeedKmh = 8,
				startSpeedKmh = 40,
				shiftSpeedKmh = 20,
				tier = 4,
				gearSeconds = gearSeconds,
				colorHex = "",
			}
			local random = createRandom(shiftCount * 1000 + 7)
			local rarities = {}
			for index = 1, 20000 do
				rarities[index] = runWithShifts(testCar, startWithRarity(5000), 0.05, random).rarity
			end
			table.sort(rarities)
			return rarities[10000], rarities[19900]
		end
		local fewMedian, fewRare = getSpread(3)
		local manyMedian, manyRare = getSpread(12)
		assert(math.abs(math.log10(manyMedian / fewMedian)) < 0.5, `{fewMedian}, {manyMedian}`)
		-- Con lo stesso errore a ogni click, il margine che si stringe pesa un po' diversamente.
		assert(math.abs(math.log10(manyRare / fewRare)) < 0.7, `{fewRare}, {manyRare}`)
	end,

	["la distanza non cambia dopo lo scadere"] = function()
		local run = RaceMath.newRun(car, startWithRarity(500))
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
		local finalDistance = run.distance
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS + 100)
		assert(run.distance == finalDistance)
	end,

	["l'auto disegnata non torna mai indietro e poi si ferma"] = function()
		local run = RaceMath.newRun(gearlessCar, startWithRarity(RaceConfig.MAX_CLICK_RARITY))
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
		assert(previousDistance < ZoneConfig.ROAD_LENGTH, "la strada è troppo corta")
		-- Caso peggiore: tutta la fortuna all'ultimo cambio, con poco tempo per accelerare.
		for _, data in CarConfig.CAR_LIST do
			local count = 0
			run = runWithShifts(data, startWithRarity(2), 0.03, function()
				count += 1
				return if count == #data.gearSeconds then 1 - 2 ^ -53 else 0
			end)
			assert(run.rarity == LuckConfig.getMaxRarity(1, data))
			local lastDistance = RaceMath.getVisualDistance(run, stopSeconds)
			assert(lastDistance < ZoneConfig.ROAD_LENGTH, `{data.id}: arriva a {lastDistance}`)
		end
	end,

	["la frenata è solo scena: i metri validi sono quelli allo scadere"] = function()
		local run = RaceMath.newRun(gearlessCar, startWithRarity(250000))
		RaceMath.advance(run, RaceConfig.DURATION_SECONDS)
		local official = run.distance
		assert(RaceMath.getParachuteSeconds(run) == RaceConfig.DURATION_SECONDS)
		local stopSeconds = RaceMath.getStopSeconds(run)
		RaceMath.advance(run, stopSeconds)
		assert(RaceMath.getVisualDistance(run, stopSeconds) > official, "l'auto non frena")
		local finishSeconds = RaceMath.getFinishSeconds(run)
		assert(math.abs(RaceMath.getVisualDistance(run, finishSeconds) - official) < 1e-9)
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
		assert(RaceMath.getRoadZ(0) == -RaceMath.getRoadZ(ZoneConfig.ROAD_LENGTH))
		assert(RaceMath.getRoadZ(0) > RaceMath.getRoadZ(1))
	end,
}
